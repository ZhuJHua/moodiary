use std::collections::BTreeMap;
use std::num::NonZeroU32;
use std::path::Path;
use std::sync::LazyLock;

use llama_cpp_2::context::LlamaContext;
use llama_cpp_2::context::params::{
    KvCacheType, LlamaContextParams, LlamaContextType, LlamaPoolingType,
};
use llama_cpp_2::context::session::SeqState;
use llama_cpp_2::llama_backend::LlamaBackend;
use llama_cpp_2::llama_batch::LlamaBatchExt;
use llama_cpp_2::model::params::LlamaModelParams;
use llama_cpp_2::model::{DflashVariant, LlamaModel};
use llama_cpp_2::token::LlamaToken;
use llama_cpp_2::vocab::LlamaVocab;

use crate::api::llama::{LlamaErrorKind, PromptPart};
use crate::draft::{DflashDraft, Draft, MTP_SPAN, MtpDraft};
use crate::log;
use crate::worker::{Cancel, Result, error, native};

pub static BACKEND: LazyLock<LlamaBackend> =
    LazyLock::new(|| LlamaBackend::init().expect("the backend is initialized once"));

/// Prompt tokens evaluated between two cancellation checks. 256 already runs at
/// full speed and keeps a check within about two seconds on the 27B model.
pub const PROMPT_BATCH: usize = 256;
pub const POOLED_SEQUENCES: usize = 8;

const USER_TURN: &str = "<|im_start|>user\n";
const ASSISTANT_TURN: &str = "<|im_start|>assistant\n";

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    Generation,
    Embedding,
    Reranking,
}

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Output {
    None,
    LastLogits,
    AllLogits,
    Embeddings,
}

pub struct Tokens {
    pub ids: Vec<LlamaToken>,
    /// Positions where a user turn's text starts.
    pub user_turns: Vec<usize>,
    /// Position right after the last assistant turn header, before `<think>`.
    pub assistant_turn: Option<usize>,
}

pub struct LoadPlan {
    pub model: LlamaModelParams,
    pub draft: LlamaModelParams,
    pub context: ContextPlan,
}

/// The part of a load plan that applies once the model is loaded.
#[derive(Clone, Copy)]
pub struct ContextPlan {
    pub moe_cache_bytes: usize,
    pub use_mtp: bool,
}

pub struct Checkpoint {
    /// Recurrent state of a hybrid model.
    pub target: Option<SeqState>,
    pub draft: Option<Vec<f32>>,
}

/// Adds `token` to `batch` and returns its index.
pub fn push_token(
    batch: &mut LlamaBatchExt<'_, '_>,
    sequence: i32,
    token: LlamaToken,
    position: usize,
) -> Result<i32> {
    let index = batch.add_token(sequence, token).map_err(native)?;
    batch
        .set_positions(index, [position as i32, 0, 0, 0])
        .map_err(native)?;
    Ok(index)
}

pub fn decode_batch(batch: LlamaBatchExt<'_, '_>, operation: &str) -> Result<()> {
    if batch.decode().is_err() || log::out_of_memory() {
        return Err(log::failure(operation, LlamaErrorKind::Native));
    }
    Ok(())
}

pub struct Session<'model> {
    pub model: &'model LlamaModel,
    pub vocab: LlamaVocab<'model>,
    /// Dropped before `context`, which it references via `ctx_other`.
    pub draft: Option<Draft<'model>>,
    pub context: LlamaContext<'model>,
    pub context_length: usize,
    kind: Kind,
    /// Tokens the context holds, for reusing the common prefix of the next prompt.
    pub history: Vec<LlamaToken>,
    /// States that removing tokens does not bring back, by token count.
    pub checkpoints: BTreeMap<usize, Checkpoint>,
}

fn threads() -> i32 {
    #[cfg(target_os = "macos")]
    {
        unsafe extern "C" {
            fn sysctlbyname(
                name: *const std::ffi::c_char,
                oldp: *mut std::ffi::c_void,
                oldlenp: *mut usize,
                newp: *const std::ffi::c_void,
                newlen: usize,
            ) -> std::ffi::c_int;
        }
        let mut count: i32 = 0;
        let mut size = size_of::<i32>();
        let rc = unsafe {
            sysctlbyname(
                c"hw.perflevel0.physicalcpu".as_ptr(),
                (&raw mut count).cast(),
                &raw mut size,
                std::ptr::null(),
                0,
            )
        };
        if rc == 0 && size == size_of::<i32>() && count > 0 {
            return count.clamp(4, 10);
        }
    }
    #[cfg(target_os = "windows")]
    {
        (num_cpus::get_physical() as i32).clamp(4, 12)
    }
    #[cfg(not(target_os = "windows"))]
    {
        std::thread::available_parallelism()
            .map_or(4, |n| n.get() as i32)
            .clamp(4, 10)
    }
}

const DEFAULT_DRAFT_BLOCK: usize = 16;

fn classify_model(architecture: &str, pooling: Option<&str>) -> Result<Kind> {
    let unsupported = || {
        Err(error(
            LlamaErrorKind::UnsupportedModel,
            format!("Unsupported architecture {architecture}"),
        ))
    };
    match (architecture, pooling) {
        ("qwen3", Some("3")) => Ok(Kind::Embedding),
        ("qwen3", Some("4")) => Ok(Kind::Reranking),
        ("qwen3moe", Some("3" | "4")) => unsupported(),
        ("qwen3" | "qwen3moe" | "qwen35" | "qwen35moe" | "qwen4exp", _) => Ok(Kind::Generation),
        _ => unsupported(),
    }
}

/// Load parameters and context strategy for the main and optional draft model.
#[cfg(not(target_os = "windows"))]
pub fn prepare_load(
    _path: &str,
    draft_path: Option<&str>,
    _context_length: u32,
    _pending_retrieval: u32,
) -> Result<LoadPlan> {
    let use_mtp = draft_path.is_none();
    Ok(LoadPlan {
        model: LlamaModelParams::default().with_load_mtp(use_mtp),
        draft: LlamaModelParams::default(),
        context: ContextPlan {
            moe_cache_bytes: 0,
            use_mtp,
        },
    })
}

#[cfg(target_os = "windows")]
pub fn prepare_load(
    path: &str,
    draft_path: Option<&str>,
    context_length: u32,
    pending_retrieval: u32,
) -> Result<LoadPlan> {
    use std::ffi::CString;
    use std::path::Path;
    use std::pin::Pin;
    use std::sync::{Mutex, PoisonError};

    use llama_cpp_2::gguf::GgufContext;
    use llama_cpp_2::model::params::{
        FitError, FitExtraModel, LlamaSplitMode, MemoryBreakdownKind,
    };

    // Below this Vulkan budget, retrieval runs on CPU and chat uses a tighter fit margin.
    // Same slack as `_meetsGB(bytes, 12)` in moodiary_local_ai's local_models.dart.
    const LOW_VRAM_LIMIT: u64 = (12 << 30) - (576 << 20);
    // Reserve VRAM for Windows DWM, Flutter UI, and Vulkan growth not deducted by VK_EXT_memory_budget.
    const LOW_VRAM_MARGIN: usize = 768 << 20;
    const DEFAULT_VRAM_MARGIN: usize = 1536 << 20;
    // Weights, KV cache and compute buffers of one retrieval model.
    const RETRIEVAL_RESERVE: usize = 1536 << 20;
    // Draft contexts share the target's compute buffers, so only weights and KV need headroom.
    const DRAFT_BASE_OVERHEAD: usize = 128 << 20;
    const DRAFT_PER_32K_OVERHEAD: usize = 256 << 20;
    // Minimum dynamic MoE cache budgets on discrete GPUs before dropping MTP or falling back.
    const MIN_MOE_CACHE_WITH_MTP: usize = 2 << 30;
    const MIN_MOE_CACHE: usize = 512 << 20;
    // Extra headroom for MoE cache allocation overhead and Vulkan runtime growth.
    const MOE_CACHE_OVERHEAD: usize = 512 << 20;
    const GGML_LOG_LEVEL_ERROR: i32 = 4;

    static FIT_LOCK: Mutex<()> = Mutex::new(());

    let Some(hardware) = crate::hardware::detect() else {
        return Err(error(
            LlamaErrorKind::Native,
            "No supported Vulkan GPU available",
        ));
    };
    let low_vram = (hardware.info.vram_bytes as u64) < LOW_VRAM_LIMIT;
    let params_on = |devices: &[usize]| {
        LlamaModelParams::default()
            .with_devices(&BACKEND, devices)
            .map(|p| p.with_split_mode(LlamaSplitMode::None))
            .map_err(|e| error(LlamaErrorKind::Native, e.to_string()))
    };
    // Reads only the header: loading the model, even without its weights, starts up every GPU.
    let read = |path: &str| {
        GgufContext::from_file(Path::new(path))
            .ok_or_else(|| log::failure("Inspect model", LlamaErrorKind::BadFile))
    };
    let number = |gguf: &GgufContext, key: &str| {
        let index = gguf.find_key(key);
        (index >= 0).then(|| gguf.val_u32(index))
    };

    let gguf = read(path)?;
    let architecture = match gguf.find_key("general.architecture") {
        index if index >= 0 => gguf.val_str(index).unwrap_or_default(),
        _ => "",
    };
    let pooling = number(&gguf, &format!("{architecture}.pooling_type")).map(|p| p.to_string());
    let kind = classify_model(architecture, pooling.as_deref())?;
    if kind != Kind::Generation {
        // Zero GPU layers would still offload large batches, so use no device at all. Main GPU -1
        // keeps that true if `with_devices(&[])` ever starts meaning "default devices".
        let params = if low_vram {
            params_on(&[])?.with_main_gpu(-1)
        } else {
            params_on(&[hardware.gpu_index])?
        };
        return Ok(LoadPlan {
            model: params,
            draft: LlamaModelParams::default(),
            context: ContextPlan {
                moe_cache_bytes: 0,
                use_mtp: false,
            },
        });
    }

    let draft = draft_path.map(read).transpose()?;
    let context_length = clamp_context_length(
        context_length,
        number(&gguf, &format!("{architecture}.context_length")).unwrap_or(0),
        draft
            .as_ref()
            .and_then(|d| number(d, "dflash.context_length")),
    );
    let draft_block = draft
        .as_ref()
        .map(|d| number(d, "dflash.block_size").map_or(DEFAULT_DRAFT_BLOCK, |n| n as usize));
    let n_blocks = number(&gguf, &format!("{architecture}.block_count")).unwrap_or(0);
    let n_nextn = number(&gguf, &format!("{architecture}.nextn_predict_layers")).unwrap_or(0);
    let n_main = n_blocks.saturating_sub(n_nextn);
    let has_mtp = draft_path.is_none() && n_nextn == 1 && n_main > 0;
    let is_moe = number(&gguf, &format!("{architecture}.expert_count")).unwrap_or(0) > 1;
    // DFlash2 draft contexts require ctx_other so FitExtraModel cannot measure them;
    // reserve the draft weights and KV budget inside the fit margin instead.
    let draft_reserve = draft_path.map_or(0, |draft| {
        let weights = std::fs::metadata(draft).map_or(0, |m| m.len() as usize);
        let ctx_chunks = (context_length as usize).div_ceil(32_768);
        weights + DRAFT_BASE_OVERHEAD + ctx_chunks * DRAFT_PER_32K_OVERHEAD
    });
    let base_margin = if low_vram {
        LOW_VRAM_MARGIN
    } else {
        DEFAULT_VRAM_MARGIN + pending_retrieval as usize * RETRIEVAL_RESERVE
    };

    let c_path = CString::new(path).expect("the header was read from this path");
    let gpu = hardware.gpu_index;

    // For MoE models that overflow VRAM, route all main experts to host RAM and fill the remaining
    // VRAM with llama.cpp's ClassLRU MoE cache instead of static partial-layer offloading.
    if is_moe && draft_path.is_none() {
        // A dry run that allocates nothing.
        let measure = |params: &LlamaModelParams, cparams: &LlamaContextParams| {
            let _guard = FIT_LOCK.lock().unwrap_or_else(PoisonError::into_inner);
            let rows = params.fit_measure(&c_path, cparams, GGML_LOG_LEVEL_ERROR);
            log::clear();
            rows.ok()?
                .into_iter()
                .find(|row| row.kind == MemoryBreakdownKind::Device)
        };
        let context_params =
            |mtp: bool| build_context_params(kind, context_length, mtp.then_some(MTP_SPAN));
        let plan = |model, moe_cache_bytes, use_mtp| LoadPlan {
            model,
            draft: LlamaModelParams::default(),
            context: ContextPlan {
                moe_cache_bytes,
                use_mtp,
            },
        };

        let full_params = params_on(&[gpu])?.with_load_mtp(has_mtp);
        // The same in every plan: the MTP context only runs the MTP block, which stays on the GPU.
        let mtp_used = if has_mtp {
            let ubatch = context_params(true).n_ubatch();
            measure(&full_params, &mtp_context_params(context_length, ubatch))
                .map(|row| row.context + row.compute)
        } else {
            Some(0)
        };
        // VRAM left after the margin, or `None` if the model does not fit.
        let headroom = |params: &LlamaModelParams, mtp: bool| {
            let row = measure(params, &context_params(mtp))?;
            let mtp_used = if mtp { mtp_used? } else { 0 };
            row.free
                .checked_sub(row.used().saturating_add(mtp_used + base_margin))
        };

        if headroom(&full_params, has_mtp).is_some() {
            return Ok(plan(full_params, 0, has_mtp));
        }
        let blocks = (0..n_main).map(|il| il.to_string()).collect::<Vec<_>>();
        let experts = CString::new(format!(
            "blk\\.({})\\.ffn_(up|down|gate|gate_up)_(ch|)exps",
            blocks.join("|")
        ))
        .expect("ASCII regex has no interior NUL");
        for (mtp, min_cache) in [(true, MIN_MOE_CACHE_WITH_MTP), (false, MIN_MOE_CACHE)] {
            if mtp && !has_mtp {
                continue;
            }
            let mut params = params_on(&[gpu])?.with_load_mtp(mtp);
            Pin::new(&mut params).add_cpu_buft_override(&experts);
            let cache =
                headroom(&params, mtp).and_then(|left| left.checked_sub(MOE_CACHE_OVERHEAD));
            if let Some(cache) = cache
                && cache >= min_cache
            {
                return Ok(plan(params, cache, mtp));
            }
        }
    }

    let fit_mtp = has_mtp && !is_moe;
    let mut main_params = params_on(&[gpu])?.with_load_mtp(fit_mtp);
    let spec_span = draft_block.or(fit_mtp.then_some(MTP_SPAN));
    let mut main_cparams = build_context_params(kind, context_length, spec_span);
    let mut mtp_mparams = params_on(&[gpu])?.with_load_mtp(true);
    let mut mtp_cparams = mtp_context_params(context_length, main_cparams.n_ubatch());
    let extra = fit_mtp.then(|| FitExtraModel {
        model_path: &c_path,
        params: &mut mtp_mparams,
        context_params: &mut mtp_cparams,
        shares_model: true,
    });
    let fitted = {
        // common_fit_params temporarily swaps the global llama logger.
        let _guard = FIT_LOCK.lock().unwrap_or_else(PoisonError::into_inner);
        Pin::new(&mut main_params).fit_params(
            &c_path,
            &mut main_cparams,
            &mut vec![base_margin + draft_reserve; llama_cpp_2::max_devices()],
            context_length,
            extra,
            GGML_LOG_LEVEL_ERROR,
        )
    };
    match fitted {
        Ok(_) => log::clear(),
        Err(FitError::Failure) => {
            return Err(error(
                LlamaErrorKind::OutOfMemory,
                "Model does not fit available device memory",
            ));
        }
        Err(FitError::Error) => {
            return Err(log::failure(
                "Fit model parameters",
                LlamaErrorKind::BadFile,
            ));
        }
    }
    Ok(LoadPlan {
        model: main_params,
        draft: params_on(&[gpu])?,
        context: ContextPlan {
            moe_cache_bytes: 0,
            use_mtp: fit_mtp,
        },
    })
}

pub fn load(
    path: &str,
    params: LlamaModelParams,
    cancel: &Cancel,
    mut progress: impl FnMut(f32) -> bool + 'static,
) -> Result<LlamaModel> {
    cancel.check()?;
    let loading = cancel.clone();
    let mut reported = -1;
    let params = params.with_progress_callback(move |value| {
        if loading.is_cancelled() {
            return false;
        }
        let percent = (value * 100.0) as i32;
        if percent <= reported {
            return true;
        }
        reported = percent;
        progress(value)
    });
    let model = LlamaModel::load_from_file(&BACKEND, path, &params);
    cancel.check()?;
    model.map_err(|_| log::failure("Load model", LlamaErrorKind::BadFile))
}

pub fn check_files(path: &str) -> Result<()> {
    let missing = |path: &str| error(LlamaErrorKind::MissingFile, path);
    if !Path::new(path).is_file() {
        return Err(missing(path));
    }
    let Some((shards, count)) = path
        .strip_suffix(".gguf")
        .and_then(|name| name.rsplit_once("-of-"))
    else {
        return Ok(());
    };
    let (Some(prefix), Ok(total)) = (shards.strip_suffix("-00001"), count.parse::<u32>()) else {
        return Ok(());
    };
    for shard in 2..=total {
        let next = format!("{prefix}-{shard:05}-of-{count}.gguf");
        if !Path::new(&next).is_file() {
            return Err(missing(&next));
        }
    }
    Ok(())
}

pub struct DraftSpec<'a> {
    pub model: &'a LlamaModel,
    pub layer_ids: &'a [i32],
    pub block_size: usize,
    pub selector_top_k: usize,
    pub mask: LlamaToken,
}

fn validate_draft<'a>(kind: Kind, draft: &'a LlamaModel) -> Result<DraftSpec<'a>> {
    let layer_ids = draft.target_layer_ids();
    let selector_top_k = draft.dflash_selector_top_k();
    let block_size = draft
        .meta_val_str("dflash.block_size")
        .ok()
        .and_then(|v| v.parse::<usize>().ok())
        .unwrap_or(DEFAULT_DRAFT_BLOCK);
    let mask = draft.vocab().mask();
    if kind != Kind::Generation
        || draft.dflash_variant() != Some(DflashVariant::Dflash2)
        || layer_ids.is_empty()
        || selector_top_k <= 0
        || block_size < 2
        || mask.0 < 0
    {
        return Err(error(
            LlamaErrorKind::UnsupportedModel,
            "Unsupported DFlash2 draft model",
        ));
    }
    Ok(DraftSpec {
        model: draft,
        layer_ids,
        block_size,
        selector_top_k: selector_top_k as usize,
        mask,
    })
}

fn kv_cache_type(kind: Kind) -> KvCacheType {
    match kind {
        Kind::Generation => KvCacheType::Q8_0,
        Kind::Embedding | Kind::Reranking => KvCacheType::F16,
    }
}

fn clamp_context_length(requested: u32, target_train: u32, draft_train: Option<u32>) -> u32 {
    let mut ctx = requested;
    if target_train > 0 {
        ctx = ctx.min(target_train);
    }
    if let Some(train) = draft_train
        && train > 0
    {
        ctx = ctx.min(train);
    }
    ctx
}

fn build_context_params(
    kind: Kind,
    context_length: u32,
    spec_span: Option<usize>,
) -> LlamaContextParams {
    let (pooling, sequences, batch) = match kind {
        Kind::Generation => (
            LlamaPoolingType::None,
            1,
            context_length.min(PROMPT_BATCH as u32),
        ),
        // A pooled sequence must fit in one ubatch.
        Kind::Embedding => (LlamaPoolingType::Last, POOLED_SEQUENCES, context_length),
        Kind::Reranking => (LlamaPoolingType::Rank, POOLED_SEQUENCES, context_length),
    };
    let threads = threads();
    let n_rs_seq = spec_span.map_or(0, |size| (size as u32).max(8).min(batch.saturating_sub(1)));
    let kv_type = kv_cache_type(kind);
    LlamaContextParams::default()
        .with_n_ctx(NonZeroU32::new(context_length))
        .with_n_batch(batch)
        .with_n_ubatch(batch)
        .with_n_seq_max(sequences as u32)
        .with_n_rs_seq(n_rs_seq)
        .with_kv_unified(kind != Kind::Generation)
        .with_type_k(kv_type)
        .with_type_v(kv_type)
        .with_n_threads(threads)
        .with_n_threads_batch(threads)
        .with_embeddings(kind != Kind::Generation)
        .with_pooling_type(pooling)
}

pub fn draft_context_params(context_length: u32, ubatch: u32) -> LlamaContextParams {
    let threads = threads();
    let kv_type = kv_cache_type(Kind::Generation);
    LlamaContextParams::default()
        .with_n_ctx(NonZeroU32::new(context_length))
        .with_n_batch(ubatch)
        .with_n_ubatch(ubatch)
        .with_n_seq_max(1)
        .with_type_k(kv_type)
        .with_type_v(kv_type)
        .with_n_threads(threads)
        .with_n_threads_batch(threads)
}

pub fn mtp_context_params(context_length: u32, ubatch: u32) -> LlamaContextParams {
    draft_context_params(context_length, ubatch).with_context_type(LlamaContextType::Mtp)
}

impl<'model> Session<'model> {
    pub fn new(
        model: &'model LlamaModel,
        draft_model: Option<&'model LlamaModel>,
        context_length: u32,
        plan: ContextPlan,
        cancel: &Cancel,
    ) -> Result<Self> {
        let architecture = model
            .meta_val_str("general.architecture")
            .unwrap_or_default();
        let pooling = model.meta_val_str(&format!("{architecture}.pooling_type"));
        let kind = classify_model(&architecture, pooling.ok().as_deref())?;
        let draft_spec = draft_model
            .map(|draft| validate_draft(kind, draft))
            .transpose()?;
        let use_mtp = plan.use_mtp && model.n_layer_nextn() == 1;
        let context_length = clamp_context_length(
            context_length,
            model.n_ctx_train(),
            draft_spec.as_ref().map(|spec| spec.model.n_ctx_train()),
        );
        let spec_span = draft_spec
            .as_ref()
            .map(|spec| spec.block_size)
            .or(use_mtp.then_some(MTP_SPAN));
        let params = build_context_params(kind, context_length, spec_span)
            .with_moe_cache_size(plan.moe_cache_bytes);
        let mut context = model
            .new_context(&BACKEND, params)
            .map_err(|_| log::failure("Create context", LlamaErrorKind::Native))?;
        cancel.check()?;
        let draft = match draft_spec {
            Some(spec) => {
                let draft = DflashDraft::new(&spec, &mut context, context_length, cancel)?;
                Some(Draft::Dflash(draft))
            }
            None if use_mtp => {
                MtpDraft::new(model, &mut context, context_length, cancel)?.map(Draft::Mtp)
            }
            None => None,
        };
        let mut session = Session {
            model,
            vocab: model.vocab(),
            draft,
            context,
            context_length: context_length as usize,
            kind,
            history: Vec::new(),
            checkpoints: BTreeMap::new(),
        };
        if kind == Kind::Generation {
            // Fault mmap weight pages and compile GPU pipelines before the first prompt.
            let token = [session.vocab.bos(), session.vocab.eos()]
                .into_iter()
                .find(|t| t.0 >= 0)
                .unwrap_or(LlamaToken(0));
            session.decode(&[&[token]], 0, Output::None)?;
            session.advance_draft(&[token], 0)?;
            if let Some(draft) = &mut session.draft {
                draft.finish()?;
            }
            session.context.synchronize();
            session.check_oom()?;
            session.reset();
            cancel.check()?;
        }
        Ok(session)
    }

    pub fn expect(&self, kind: Kind) -> Result<()> {
        if self.kind != kind {
            return Err(error(
                LlamaErrorKind::InvalidRequest,
                "The loaded model does not support this call",
            ));
        }
        Ok(())
    }

    pub fn fits(&self, tokens: usize) -> Result<()> {
        if tokens > self.context_length {
            return Err(error(
                LlamaErrorKind::ContextOverflow,
                format!("{tokens} tokens exceed {}", self.context_length),
            ));
        }
        Ok(())
    }

    pub fn encode(&self, text: &str, special: bool) -> Vec<LlamaToken> {
        self.vocab.tokenize(text.as_bytes(), false, special)
    }

    pub fn tokenize(&self, prompt: &[PromptPart]) -> Tokens {
        let mut tokens = Tokens {
            ids: Vec::new(),
            user_turns: Vec::new(),
            assistant_turn: None,
        };
        for part in prompt {
            if part.special
                && let Some(rest) = part.text.strip_prefix(ASSISTANT_TURN)
            {
                tokens.ids.extend(self.encode(ASSISTANT_TURN, true));
                tokens.assistant_turn = Some(tokens.ids.len());
                if !rest.is_empty() {
                    tokens.ids.extend(self.encode(rest, true));
                }
                continue;
            }
            tokens.ids.extend(self.encode(&part.text, part.special));
            if part.special && part.text == USER_TURN {
                tokens.user_turns.push(tokens.ids.len());
            }
        }
        tokens
    }

    /// Evaluates one row per sequence, the first token of each at position `start`.
    pub fn decode(&mut self, rows: &[&[LlamaToken]], start: usize, output: Output) -> Result<()> {
        let mut batch = LlamaBatchExt::new(&mut self.context);
        for (sequence, row) in rows.iter().enumerate() {
            for (i, &token) in row.iter().enumerate() {
                let index = push_token(&mut batch, sequence as i32, token, start + i)?;
                match output {
                    Output::LastLogits if i + 1 == row.len() => {
                        batch.set_output_logits(index, true)
                    }
                    Output::AllLogits => batch.set_output_logits(index, true),
                    Output::Embeddings => batch.set_output_embeddings(index, true),
                    _ => Ok(()),
                }
                .map_err(native)?;
            }
        }
        decode_batch(batch, "Decode").inspect_err(|_| self.reset())
    }

    /// GPU backends (Metal / Vulkan) report async OOM via the log once synchronized.
    pub fn check_oom(&mut self) -> Result<()> {
        if log::out_of_memory() {
            self.reset();
            return Err(log::failure("Decode", LlamaErrorKind::Native));
        }
        Ok(())
    }

    /// Advances the draft with the `tokens` just decoded by the target starting at `start`.
    pub fn advance_draft(&mut self, tokens: &[LlamaToken], start: usize) -> Result<()> {
        let Some(draft) = &mut self.draft else {
            return Ok(());
        };
        draft
            .advance(&mut self.context, tokens, start)
            .inspect_err(|_| self.reset())
    }

    pub fn reset(&mut self) {
        self.history.clear();
        self.checkpoints.clear();
        self.context.clear_kv_cache();
        if let Some(draft) = &mut self.draft {
            draft.clear();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn architecture_classification_allows_qwen3_generation_without_hijacking_retrieval() {
        assert_eq!(
            classify_model("qwen3", Some("3")).ok(),
            Some(Kind::Embedding)
        );
        assert_eq!(
            classify_model("qwen3", Some("4")).ok(),
            Some(Kind::Reranking)
        );
        assert_eq!(classify_model("qwen3", None).ok(), Some(Kind::Generation));
        assert_eq!(
            classify_model("qwen3", Some("0")).ok(),
            Some(Kind::Generation)
        );
        assert_eq!(
            classify_model("qwen3moe", None).ok(),
            Some(Kind::Generation)
        );
        assert_eq!(classify_model("qwen3moe", Some("3")).ok(), None);
        assert_eq!(classify_model("qwen35", None).ok(), Some(Kind::Generation));
        assert_eq!(
            classify_model("qwen35moe", None).ok(),
            Some(Kind::Generation)
        );
        assert_eq!(
            classify_model("qwen4exp", None).ok(),
            Some(Kind::Generation)
        );
        assert_eq!(classify_model("llama", None).ok(), None);
    }

    #[test]
    fn context_length_clamps_to_trained_limits() {
        assert_eq!(clamp_context_length(131_072, 262_144, None), 131_072);
        assert_eq!(clamp_context_length(131_072, 32_768, None), 32_768);
        assert_eq!(clamp_context_length(65_536, 0, None), 65_536);
        assert_eq!(
            clamp_context_length(131_072, 262_144, Some(262_144)),
            131_072
        );
        assert_eq!(clamp_context_length(131_072, 262_144, Some(65_536)), 65_536);
        assert_eq!(clamp_context_length(131_072, 262_144, Some(0)), 131_072);
    }
}
