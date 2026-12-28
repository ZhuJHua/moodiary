use std::collections::BTreeMap;
use std::num::NonZeroU32;
use std::path::Path;
use std::sync::LazyLock;

use llama_cpp_2::context::LlamaContext;
use llama_cpp_2::context::params::{
    KvCacheType, LlamaAttentionType, LlamaContextParams, LlamaContextType, LlamaPoolingType,
};
use llama_cpp_2::context::session::SeqState;
use llama_cpp_2::llama_backend::LlamaBackend;
use llama_cpp_2::llama_batch::LlamaBatchExt;
use llama_cpp_2::model::params::LlamaModelParams;
use llama_cpp_2::model::{DflashVariant, LlamaModel};
use llama_cpp_2::token::LlamaToken;
use llama_cpp_2::vocab::LlamaVocab;

use crate::api::llama::{LlamaErrorKind, PromptPart};
use crate::log;
use crate::worker::{Cancel, Result, error};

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

/// On Metal, verifying a second draft slows the MoE models down on anything but predictable text.
#[cfg(target_os = "macos")]
pub const MTP_MAX_DRAFT: usize = 1;
#[cfg(not(target_os = "macos"))]
pub const MTP_MAX_DRAFT: usize = 3;
/// Caps speculative verify batch size when a discrete GPU MoE cache is active, avoiding cache thrash.
pub const MTP_MAX_DRAFT_MOE_CACHE: usize = 1;
/// Tokens that may wait to be decoded together with the next MTP draft, which saves a decode per round.
const MTP_QUEUE_MAX: usize = 16;

pub struct LoadPlan {
    pub model: LlamaModelParams,
    pub draft: LlamaModelParams,
    pub moe_cache_bytes: usize,
    pub use_mtp: bool,
}

pub struct DflashDraft<'model> {
    pub context: LlamaContext<'model>,
    pub ubatch: usize,
    pub block_size: usize,
    pub selector_top_k: usize,
    pub mask: LlamaToken,
}

pub struct MtpDraft<'model> {
    pub context: LlamaContext<'model>,
    pub n_batch_tgt: u32,
    pub max_draft: usize,
    pub dev_rows: bool,
    /// Next position not yet decoded into the context (`synced + queue.len() == history.len()`).
    pub synced: usize,
    /// Tokens after `synced` that are not decoded yet, each with the target state before it.
    pub queue: Vec<(LlamaToken, Vec<f32>)>,
    /// Target state of the last token, for the token after it.
    pub pending_h: Vec<f32>,
    pub h_checkpoints: BTreeMap<usize, Vec<f32>>,
}

impl MtpDraft<'_> {
    /// Decodes the queue, then `anchor` if given. Returns the batch index of `anchor`.
    pub fn catch_up(&mut self, anchor: Option<LlamaToken>) -> Result<i32> {
        let rejected = |e: &dyn std::fmt::Display| error(LlamaErrorKind::Native, e.to_string());
        let queued = self.queue.iter().map(|(token, h)| (*token, h));
        let mut index = 0;
        let mut position = self.synced;
        let mut batch = LlamaBatchExt::new(&mut self.context);
        for (token, h) in queued.chain(anchor.map(|token| (token, &self.pending_h))) {
            index = batch.add_token(0, token).map_err(|e| rejected(&e))?;
            batch
                .set_positions(index, [position as i32, 0, 0, 0])
                .map_err(|e| rejected(&e))?;
            batch
                .set_embedding_state(index, h)
                .map_err(|e| rejected(&e))?;
            position += 1;
        }
        if position == self.synced {
            return Ok(index);
        }
        if anchor.is_some() {
            batch
                .set_output_logits(index, true)
                .map_err(|e| rejected(&e))?;
        }
        if batch.decode().is_err() || log::out_of_memory() {
            return Err(log::failure("Decode MTP draft", LlamaErrorKind::Native));
        }
        self.synced = position;
        self.queue.clear();
        Ok(index)
    }

    /// Drops the tokens from `keep` on.
    pub fn truncate(&mut self, keep: usize) {
        if truncate_mtp_queue(
            &mut self.synced,
            &mut self.queue,
            &mut self.pending_h,
            &self.h_checkpoints,
            keep,
        ) {
            trim_draft(&mut self.context, keep);
        }
    }
}

fn truncate_mtp_queue(
    synced: &mut usize,
    queue: &mut Vec<(LlamaToken, Vec<f32>)>,
    pending_h: &mut Vec<f32>,
    h_checkpoints: &BTreeMap<usize, Vec<f32>>,
    keep: usize,
) -> bool {
    if keep < *synced {
        *synced = keep;
        queue.clear();
        match h_checkpoints.get(&keep) {
            Some(saved) => pending_h.copy_from_slice(saved),
            None => pending_h.fill(0.0),
        }
        return true;
    }
    let keep_queued = (keep - *synced).min(queue.len());
    if let Some((_, h)) = queue.drain(keep_queued..).next() {
        *pending_h = h;
    }
    false
}

/// Clears the whole draft context when it cannot drop only the tokens from `keep` on.
pub fn trim_draft(context: &mut LlamaContext<'_>, keep: usize) {
    let pos_min = context.kv_cache_seq_pos_min(0);
    if (pos_min >= 0 && (keep as i32) < pos_min)
        || context.kv_cache_seq_rm(0, Some(keep as u32), None).is_err()
    {
        context.clear_kv_cache();
    }
}

impl Drop for MtpDraft<'_> {
    fn drop(&mut self) {
        if self.dev_rows {
            self.context.clear_context_state_source();
        }
    }
}

pub enum Draft<'model> {
    Dflash(DflashDraft<'model>),
    Mtp(MtpDraft<'model>),
}

impl<'model> Draft<'model> {
    pub fn context_mut(&mut self) -> &mut LlamaContext<'model> {
        match self {
            Draft::Dflash(d) => &mut d.context,
            Draft::Mtp(m) => &mut m.context,
        }
    }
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
    /// Recurrent states of hybrid models by token count.
    pub checkpoints: BTreeMap<usize, SeqState>,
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
        moe_cache_bytes: 0,
        use_mtp,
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
    // Reserve VRAM for Windows DWM, Flutter UI, and Vulkan scratch buffers.
    const LOW_VRAM_MARGIN: usize = 768 << 20;
    const DEFAULT_VRAM_MARGIN: usize = 1024 << 20;
    // Weights, KV cache and compute buffers of one retrieval model.
    const RETRIEVAL_RESERVE: usize = 1536 << 20;
    // Draft contexts share the target's compute buffers, so only weights and KV need headroom.
    const DRAFT_BASE_OVERHEAD: usize = 128 << 20;
    const DRAFT_PER_32K_OVERHEAD: usize = 256 << 20;
    // Minimum dynamic MoE cache budgets on discrete GPUs before dropping MTP or falling back.
    const MIN_MOE_CACHE_WITH_MTP: usize = 2 << 30;
    const MIN_MOE_CACHE: usize = 512 << 20;
    // Covers the persistent Vulkan runtime pool (~870 MiB on first load) so WDDM does not evict the cache.
    const MOE_CACHE_OVERHEAD: usize = 1024 << 20;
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
            moe_cache_bytes: 0,
            use_mtp: false,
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

    // Measure GPU free/used bytes via no_alloc dry-run without triggering partial-layer splits.
    let measure_gpu = |params: &LlamaModelParams,
                       cparams: &LlamaContextParams,
                       mtp_cparams: Option<&LlamaContextParams>|
     -> Option<(usize, usize)> {
        let _guard = FIT_LOCK.lock().unwrap_or_else(PoisonError::into_inner);
        let rows = params
            .fit_measure(&c_path, cparams, GGML_LOG_LEVEL_ERROR)
            .ok()?;
        let dev = rows
            .iter()
            .find(|r| r.kind == MemoryBreakdownKind::Device)?;
        if dev.free == 0 {
            return None;
        }
        let mut used = dev.used();
        if let Some(mtp_c) = mtp_cparams {
            let mtp_rows = params
                .fit_measure(&c_path, mtp_c, GGML_LOG_LEVEL_ERROR)
                .ok()?;
            if let Some(mtp_dev) = mtp_rows
                .iter()
                .find(|r| r.kind == MemoryBreakdownKind::Device)
            {
                used = used
                    .saturating_add(mtp_dev.context)
                    .saturating_add(mtp_dev.compute);
            }
        }
        log::clear();
        Some((dev.free, used))
    };

    // For MoE models that overflow VRAM, route all main experts to host RAM and fill the remaining
    // VRAM with llama.cpp's ClassLRU MoE cache instead of static partial-layer offloading.
    if is_moe && draft_path.is_none() {
        let full_cparams = build_context_params(
            kind,
            context_length,
            has_mtp.then_some(MTP_MAX_DRAFT + 1),
            0,
        );
        let mtp_cparams = build_mtp_context_params(kind, context_length, full_cparams.n_ubatch());
        let full_params = params_on(&[gpu])?.with_load_mtp(has_mtp);
        if let Some((free, used)) =
            measure_gpu(&full_params, &full_cparams, has_mtp.then_some(&mtp_cparams))
            && used.saturating_add(base_margin) <= free
        {
            return Ok(LoadPlan {
                model: full_params,
                draft: params_on(&[gpu])?,
                moe_cache_bytes: 0,
                use_mtp: has_mtp,
            });
        }

        if has_mtp {
            let mut mtp_moe_params = params_on(&[gpu])?.with_load_mtp(true);
            {
                let mut pin = Pin::new(&mut mtp_moe_params);
                for il in 0..n_main {
                    let pat =
                        CString::new(format!("blk\\.{il}\\.ffn_(up|down|gate|gate_up)_(ch|)exps"))
                            .expect("ASCII regex has no interior NUL");
                    pin.as_mut().add_cpu_buft_override(&pat);
                }
            }
            let moe_cparams =
                build_context_params(kind, context_length, Some(MTP_MAX_DRAFT_MOE_CACHE + 1), 0);
            if let Some((free, used)) =
                measure_gpu(&mtp_moe_params, &moe_cparams, Some(&mtp_cparams))
            {
                let surplus = free.saturating_sub(
                    used.saturating_add(base_margin)
                        .saturating_add(MOE_CACHE_OVERHEAD),
                );
                if surplus >= MIN_MOE_CACHE_WITH_MTP {
                    return Ok(LoadPlan {
                        model: mtp_moe_params,
                        draft: params_on(&[gpu])?,
                        moe_cache_bytes: surplus,
                        use_mtp: true,
                    });
                }
            }
        }

        let mut cpu_moe_params = params_on(&[gpu])?.with_load_mtp(false);
        Pin::new(&mut cpu_moe_params).add_cpu_moe_override();
        let plain_cparams = build_context_params(kind, context_length, None, 0);
        if let Some((free, used)) = measure_gpu(&cpu_moe_params, &plain_cparams, None) {
            let surplus = free.saturating_sub(
                used.saturating_add(base_margin)
                    .saturating_add(MOE_CACHE_OVERHEAD),
            );
            if surplus >= MIN_MOE_CACHE {
                return Ok(LoadPlan {
                    model: cpu_moe_params,
                    draft: params_on(&[gpu])?,
                    moe_cache_bytes: surplus,
                    use_mtp: false,
                });
            }
        }
    }

    let fit_mtp = has_mtp && !is_moe;
    let mut main_params = params_on(&[gpu])?.with_load_mtp(fit_mtp);
    let spec_span = draft_block.or(fit_mtp.then_some(MTP_MAX_DRAFT + 1));
    let mut main_cparams = build_context_params(kind, context_length, spec_span, 0);
    let mut mtp_mparams = params_on(&[gpu])?.with_load_mtp(true);
    let mut mtp_cparams = build_mtp_context_params(kind, context_length, main_cparams.n_ubatch());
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
        moe_cache_bytes: 0,
        use_mtp: fit_mtp,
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

struct DraftSpec<'a> {
    model: &'a LlamaModel,
    layer_ids: &'a [i32],
    block_size: usize,
    selector_top_k: usize,
    mask: LlamaToken,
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
    moe_cache_bytes: usize,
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
    let mut params = LlamaContextParams::default()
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
        .with_pooling_type(pooling);
    if moe_cache_bytes > 0 && kind == Kind::Generation {
        params = params.with_moe_cache_size(moe_cache_bytes);
    }
    params
}

fn build_mtp_context_params(kind: Kind, context_length: u32, ubatch: u32) -> LlamaContextParams {
    let threads = threads();
    let kv_type = kv_cache_type(kind);
    LlamaContextParams::default()
        .with_context_type(LlamaContextType::Mtp)
        .with_n_ctx(NonZeroU32::new(context_length))
        .with_n_batch(ubatch)
        .with_n_ubatch(ubatch)
        .with_n_seq_max(1)
        .with_type_k(kv_type)
        .with_type_v(kv_type)
        .with_n_threads(threads)
        .with_n_threads_batch(threads)
}

impl<'model> Session<'model> {
    pub fn new(
        model: &'model LlamaModel,
        draft_model: Option<&'model LlamaModel>,
        context_length: u32,
        moe_cache_bytes: usize,
        load_mtp: bool,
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
        let use_mtp = kind == Kind::Generation
            && draft_spec.is_none()
            && load_mtp
            && model.n_layer_nextn() == 1;
        let mtp_max_draft = if moe_cache_bytes > 0 {
            MTP_MAX_DRAFT_MOE_CACHE
        } else {
            MTP_MAX_DRAFT
        };
        let context_length = clamp_context_length(
            context_length,
            model.n_ctx_train(),
            draft_spec.as_ref().map(|spec| spec.model.n_ctx_train()),
        );
        let spec_span = draft_spec
            .as_ref()
            .map(|spec| spec.block_size)
            .or(use_mtp.then_some(mtp_max_draft + 1));
        let params = build_context_params(kind, context_length, spec_span, moe_cache_bytes);
        let ubatch = params.n_ubatch();
        let mut context = model
            .new_context(&BACKEND, params)
            .map_err(|_| log::failure("Create context", LlamaErrorKind::Native))?;
        cancel.check()?;
        let draft = match draft_spec {
            Some(spec) => {
                for &layer in spec.layer_ids {
                    context.set_embeddings_layer_inp(layer as u32, true);
                }
                context.set_embeddings_layer_inp_dev(true);
                let threads = threads();
                let kv_type = kv_cache_type(kind);
                let draft_params = LlamaContextParams::default()
                    .with_n_ctx(NonZeroU32::new(context_length))
                    .with_n_batch(ubatch)
                    .with_n_ubatch(ubatch)
                    .with_n_seq_max(1)
                    .with_swa_full(false)
                    .with_type_k(kv_type)
                    .with_type_v(kv_type)
                    .with_n_threads(threads)
                    .with_n_threads_batch(threads)
                    .with_attention_type(LlamaAttentionType::NonCausal);
                let mut draft_context = spec
                    .model
                    .new_context_with_ctx_other(&BACKEND, draft_params, &context)
                    .map_err(|_| log::failure("Create draft context", LlamaErrorKind::Native))?;
                cancel.check()?;
                if !draft_context.supports_embedding_rows() {
                    return Err(error(
                        LlamaErrorKind::UnsupportedModel,
                        "Draft context does not support target device feature rows",
                    ));
                }
                draft_context.set_embeddings_nextn(true, false);
                Some(Draft::Dflash(DflashDraft {
                    context: draft_context,
                    ubatch: ubatch as usize,
                    block_size: spec.block_size,
                    selector_top_k: spec.selector_top_k,
                    mask: spec.mask,
                }))
            }
            None if use_mtp => {
                context.set_embeddings_nextn(true, false);
                let mtp_params = build_mtp_context_params(kind, context_length, ubatch);
                match model.new_context_with_ctx_other(&BACKEND, mtp_params, &context) {
                    Ok(mut mtp_context) => {
                        cancel.check()?;
                        mtp_context.set_embeddings_nextn(true, true);
                        // SAFETY: `draft` is declared before `context` on `Session`, so `MtpDraft::drop`
                        // clears the state source before `context` drops; both run on one worker thread.
                        let dev_rows = context.set_embeddings_nextn_dev(true).is_ok()
                            && unsafe { mtp_context.set_context_state_source(&mut context) }
                                .is_ok();
                        if !dev_rows {
                            mtp_context.clear_context_state_source();
                            let _ = context.set_embeddings_nextn_dev(false);
                        }
                        let n_embd = usize::try_from(model.n_embd_out()).unwrap_or(0);
                        Some(Draft::Mtp(MtpDraft {
                            context: mtp_context,
                            n_batch_tgt: ubatch,
                            max_draft: mtp_max_draft,
                            dev_rows,
                            synced: 0,
                            queue: Vec::new(),
                            pending_h: vec![0.0; n_embd],
                            h_checkpoints: BTreeMap::new(),
                        }))
                    }
                    Err(_) => {
                        context.set_embeddings_nextn(false, false);
                        log::clear();
                        None
                    }
                }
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
            session.inject_draft(&[token], 0)?;
            if let Some(Draft::Mtp(mtp)) = &mut session.draft {
                mtp.catch_up(None)?;
            }
            session.context.synchronize();
            if let Some(draft) = &mut session.draft {
                draft.context_mut().synchronize();
            }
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
        let rejected = |e: &dyn std::fmt::Display| error(LlamaErrorKind::Native, e.to_string());
        let mut batch = LlamaBatchExt::new(&mut self.context);
        for (sequence, row) in rows.iter().enumerate() {
            for (i, &token) in row.iter().enumerate() {
                let index = batch
                    .add_token(sequence as i32, token)
                    .map_err(|e| rejected(&e))?;
                batch
                    .set_positions(index, [(start + i) as i32, 0, 0, 0])
                    .map_err(|e| rejected(&e))?;
                match output {
                    Output::LastLogits if i + 1 == row.len() => {
                        batch.set_output_logits(index, true)
                    }
                    Output::AllLogits => batch.set_output_logits(index, true),
                    Output::Embeddings => batch.set_output_embeddings(index, true),
                    _ => Ok(()),
                }
                .map_err(|e| rejected(&e))?;
            }
        }
        let decoded = batch.decode();
        if decoded.is_err() || log::out_of_memory() {
            self.reset();
            return Err(log::failure("Decode", LlamaErrorKind::Native));
        }
        Ok(())
    }

    /// GPU backends (Metal / Vulkan) report async OOM via the log once synchronized.
    pub fn check_oom(&mut self) -> Result<()> {
        if log::out_of_memory() {
            self.reset();
            return Err(log::failure("Decode", LlamaErrorKind::Native));
        }
        Ok(())
    }

    /// Advances the draft context with the `tokens` just decoded by the target starting at `start`.
    pub fn inject_draft(&mut self, tokens: &[LlamaToken], start: usize) -> Result<()> {
        if tokens.is_empty() {
            return Ok(());
        }
        let Some(draft) = &mut self.draft else {
            return Ok(());
        };
        let rejected = |e: &dyn std::fmt::Display| error(LlamaErrorKind::Native, e.to_string());
        match draft {
            Draft::Dflash(draft) => {
                let count = tokens.len();
                let ubatch = draft.ubatch;
                for offset in (0..count).step_by(ubatch) {
                    let chunk = ubatch.min(count - offset);
                    let mut batch = LlamaBatchExt::new(&mut draft.context);
                    for i in 0..chunk {
                        let row = offset + i;
                        let index = batch
                            .add_embedding_row(0, row as i32)
                            .map_err(|e| rejected(&e))?;
                        let p = (start + row) as i32;
                        batch
                            .set_positions(index, [p, p, p, 0])
                            .map_err(|e| rejected(&e))?;
                    }
                    let decoded = batch.decode();
                    if decoded.is_err() || log::out_of_memory() {
                        self.reset();
                        return Err(log::failure(
                            "Decode draft features",
                            LlamaErrorKind::Native,
                        ));
                    }
                }
            }
            Draft::Mtp(mtp) if mtp.queue.len() + tokens.len() <= MTP_QUEUE_MAX => {
                let width = mtp.pending_h.len();
                let mut rows = vec![0.0; tokens.len() * width];
                if mtp.dev_rows {
                    self.context
                        .embeddings_nextn_rows(0, &mut rows)
                        .map_err(|e| rejected(&e))?;
                } else {
                    for (i, row) in rows.chunks_exact_mut(width).enumerate() {
                        let h = self
                            .context
                            .embeddings_nextn_ith(i as i32)
                            .map_err(|e| rejected(&e))?;
                        row.copy_from_slice(h);
                    }
                }
                // Drafting already decoded the first token.
                let known = mtp.synced + mtp.queue.len() - start;
                for (i, (&token, row)) in tokens.iter().zip(rows.chunks_exact(width)).enumerate() {
                    let before = std::mem::replace(&mut mtp.pending_h, row.to_vec());
                    if i >= known {
                        mtp.queue.push((token, before));
                    }
                }
            }
            Draft::Mtp(mtp) => {
                if let Err(e) = mtp.catch_up(None) {
                    self.reset();
                    return Err(e);
                }
                let count = tokens.len();
                let step = mtp.n_batch_tgt as usize;
                for offset in (0..count).step_by(step) {
                    let chunk = &tokens[offset..count.min(offset + step)];
                    if mtp.dev_rows {
                        self.context
                            .set_embeddings_nextn_rows(mtp.n_batch_tgt, &mtp.pending_h)
                            .map_err(|e| rejected(&e))?;
                    }
                    let mut batch = LlamaBatchExt::new(&mut mtp.context);
                    for (k, &token) in chunk.iter().enumerate() {
                        let index = batch.add_token(0, token).map_err(|e| rejected(&e))?;
                        batch
                            .set_positions(index, [(start + offset + k) as i32, 0, 0, 0])
                            .map_err(|e| rejected(&e))?;
                        if mtp.dev_rows {
                            let row = if k == 0 {
                                mtp.n_batch_tgt as i32
                            } else {
                                (offset + k - 1) as i32
                            };
                            batch
                                .set_embedding_state_row(index, row)
                                .map_err(|e| rejected(&e))?;
                        } else {
                            let h_row = if k == 0 {
                                mtp.pending_h.as_slice()
                            } else {
                                self.context
                                    .embeddings_nextn_ith((offset + k - 1) as i32)
                                    .map_err(|e| rejected(&e))?
                            };
                            batch
                                .set_embedding_state(index, h_row)
                                .map_err(|e| rejected(&e))?;
                        }
                    }
                    let decoded = batch.decode();
                    if decoded.is_err() || log::out_of_memory() {
                        self.reset();
                        return Err(log::failure("Decode MTP catch-up", LlamaErrorKind::Native));
                    }
                    let last_row = (offset + chunk.len() - 1) as u32;
                    if mtp.dev_rows {
                        self.context
                            .embeddings_nextn_rows(last_row, &mut mtp.pending_h)
                            .map_err(|e| rejected(&e))?;
                    } else {
                        let h = self
                            .context
                            .embeddings_nextn_ith(last_row as i32)
                            .map_err(|e| rejected(&e))?;
                        mtp.pending_h.copy_from_slice(h);
                    }
                }
                mtp.synced = start + count;
            }
        }
        Ok(())
    }

    pub fn reset(&mut self) {
        self.history.clear();
        self.checkpoints.clear();
        self.context.clear_kv_cache();
        if let Some(draft) = &mut self.draft {
            match draft {
                Draft::Dflash(d) => d.context.clear_kv_cache(),
                Draft::Mtp(m) => {
                    m.context.clear_kv_cache();
                    m.synced = 0;
                    m.queue.clear();
                    m.pending_h.fill(0.0);
                    m.h_checkpoints.clear();
                }
            }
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

    #[test]
    fn truncate_mtp_queue_recovers_pending_h_from_dropped_entry() {
        let mut synced = 10;
        let mut queue = vec![
            (LlamaToken(10), vec![9.0, 9.5]),
            (LlamaToken(11), vec![10.0, 10.5]),
            (LlamaToken(12), vec![11.0, 11.5]),
        ];
        let mut pending_h = vec![12.0, 12.5];
        let checkpoints = BTreeMap::from([(6, vec![5.0, 5.5])]);

        // Truncate inside queue: keep pos 0..11 -> recovers h_10 from queue[1].
        assert!(!truncate_mtp_queue(
            &mut synced,
            &mut queue,
            &mut pending_h,
            &checkpoints,
            11,
        ));
        assert_eq!(synced, 10);
        assert_eq!(queue.len(), 1);
        assert_eq!(queue[0].0, LlamaToken(10));
        assert_eq!(pending_h, vec![10.0, 10.5]);

        // No-op truncate at current end keeps pending_h intact.
        assert!(!truncate_mtp_queue(
            &mut synced,
            &mut queue,
            &mut pending_h,
            &checkpoints,
            11,
        ));
        assert_eq!(pending_h, vec![10.0, 10.5]);

        // Truncate at synced boundary drops remaining queue and recovers h_9 from queue[0].
        assert!(!truncate_mtp_queue(
            &mut synced,
            &mut queue,
            &mut pending_h,
            &checkpoints,
            10,
        ));
        assert!(queue.is_empty());
        assert_eq!(pending_h, vec![9.0, 9.5]);

        // Truncate before synced with checkpoint restores checkpoint and requests KV trim.
        assert!(truncate_mtp_queue(
            &mut synced,
            &mut queue,
            &mut pending_h,
            &checkpoints,
            6,
        ));
        assert_eq!(synced, 6);
        assert_eq!(pending_h, vec![5.0, 5.5]);

        // Truncate before synced without checkpoint zeros pending_h.
        assert!(truncate_mtp_queue(
            &mut synced,
            &mut queue,
            &mut pending_h,
            &checkpoints,
            3,
        ));
        assert_eq!(synced, 3);
        assert_eq!(pending_h, vec![0.0, 0.0]);
    }
}
