use std::collections::BTreeMap;
use std::num::NonZeroU32;
use std::path::Path;
use std::sync::LazyLock;

use llama_cpp_2::context::LlamaContext;
use llama_cpp_2::context::params::{
    KvCacheType, LlamaAttentionType, LlamaContextParams, LlamaPoolingType,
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

static BACKEND: LazyLock<LlamaBackend> =
    LazyLock::new(|| LlamaBackend::init().expect("the backend is initialized once"));

#[cfg(target_os = "windows")]
pub fn backend() -> &'static LlamaBackend {
    &BACKEND
}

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

pub struct Draft<'model> {
    pub context: LlamaContext<'model>,
    pub ubatch: usize,
    pub block_size: usize,
    pub selector_top_k: usize,
    pub mask: LlamaToken,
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
    if let Some(count) = crate::hardware::physical_core_count() {
        return count.clamp(4, 12);
    }
    let max = if cfg!(target_os = "windows") { 12 } else { 10 };
    std::thread::available_parallelism()
        .map_or(4, |n| n.get() as i32)
        .clamp(4, max)
}

fn classify_model(architecture: &str, pooling: Option<&str>) -> Option<Kind> {
    match (architecture, pooling) {
        ("qwen3", Some("3")) => Some(Kind::Embedding),
        ("qwen3", Some("4")) => Some(Kind::Reranking),
        ("qwen3moe", Some("3" | "4")) => None,
        ("qwen3" | "qwen3moe" | "qwen35" | "qwen35moe" | "qwen4exp", _) => Some(Kind::Generation),
        _ => None,
    }
}

fn model_kind(model: &LlamaModel) -> Result<Kind> {
    let architecture = model
        .meta_val_str("general.architecture")
        .unwrap_or_default();
    let pooling = model.meta_val_str(&format!("{architecture}.pooling_type"));
    classify_model(&architecture, pooling.ok().as_deref()).ok_or_else(|| {
        error(
            LlamaErrorKind::UnsupportedModel,
            format!("Unsupported architecture {architecture}"),
        )
    })
}

pub struct PreparedLoad {
    pub main: LlamaModelParams,
    pub draft: Option<LlamaModelParams>,
}

#[cfg(not(target_os = "windows"))]
pub fn prepare_load(
    _path: &str,
    draft_path: Option<&str>,
    _context_length: u32,
    _cancel: &Cancel,
) -> Result<PreparedLoad> {
    Ok(PreparedLoad {
        main: LlamaModelParams::default(),
        draft: draft_path.map(|_| LlamaModelParams::default()),
    })
}

#[cfg(target_os = "windows")]
pub fn prepare_load(
    path: &str,
    draft_path: Option<&str>,
    context_length: u32,
    cancel: &Cancel,
) -> Result<PreparedLoad> {
    use std::ffi::CString;
    use std::pin::Pin;
    use std::sync::{Mutex, PoisonError};

    use llama_cpp_2::model::params::{FitError, LlamaSplitMode};

    // 12 GiB minus driver reservation slack; below this, discrete GPUs run
    // retrieval on CPU and use a tighter fit margin.
    const LOW_VRAM_LIMIT: u64 = (12 << 30) - (576 << 20);
    // Reserve VRAM for Windows DWM, Flutter UI, and Vulkan scratch buffers.
    const LOW_VRAM_MARGIN: usize = 768 << 20;
    const DEFAULT_VRAM_MARGIN: usize = 1024 << 20;
    const DRAFT_BASE_OVERHEAD: usize = 256 << 20;
    const DRAFT_PER_32K_OVERHEAD: usize = 256 << 20;
    const GGML_LOG_LEVEL_ERROR: i32 = 4;

    static FIT_LOCK: Mutex<()> = Mutex::new(());

    let Some(gpu) = crate::hardware::selected_gpu() else {
        return Err(error(
            LlamaErrorKind::Native,
            "No supported Vulkan GPU available",
        ));
    };

    // Read GGUF metadata without allocating weights so fit_params uses the clamped context.
    let meta_params = LlamaModelParams::default().with_no_alloc(true);
    let meta_model = LlamaModel::load_from_file(&BACKEND, path, &meta_params)
        .map_err(|_| log::failure("Inspect model", LlamaErrorKind::BadFile))?;
    cancel.check()?;
    let kind = model_kind(&meta_model)?;
    let meta_draft = draft_path
        .map(|draft| {
            LlamaModel::load_from_file(&BACKEND, draft, &meta_params)
                .map_err(|_| log::failure("Inspect draft model", LlamaErrorKind::BadFile))
        })
        .transpose()?;
    cancel.check()?;
    let draft_block = meta_draft
        .as_ref()
        .map(|draft| validate_draft(kind, draft).map(|spec| spec.block_size))
        .transpose()?;
    let context_length = clamp_context_length(
        context_length,
        meta_model.n_ctx_train(),
        meta_draft.as_ref().map(|d| d.n_ctx_train()),
    );
    drop(meta_draft);
    drop(meta_model);

    let low_vram_discrete = !gpu.unified && gpu.vram_bytes < LOW_VRAM_LIMIT;
    if kind != Kind::Generation && low_vram_discrete {
        return Ok(PreparedLoad {
            main: LlamaModelParams::default().with_n_gpu_layers(0),
            draft: None,
        });
    }

    let gpu_params = || -> Result<LlamaModelParams> {
        LlamaModelParams::default()
            .with_devices(&BACKEND, &[gpu.index])
            .map_err(|e| error(LlamaErrorKind::Native, e.to_string()))
            .map(|p| p.with_split_mode(LlamaSplitMode::None))
    };

    let mut main_params = gpu_params()?;
    if kind != Kind::Generation {
        return Ok(PreparedLoad {
            main: main_params,
            draft: None,
        });
    }

    let (mut cparams, _) = build_context_params(kind, context_length, draft_block);
    let path_cstr =
        CString::new(path).map_err(|e| error(LlamaErrorKind::InvalidRequest, e.to_string()))?;
    // DFlash2 draft contexts require ctx_other so FitExtraModel cannot measure them;
    // reserve the draft weights and KV/scratch budget inside the fit margin instead.
    let draft_reserve = draft_path.map_or(0, |draft| {
        let weights = std::fs::metadata(draft)
            .ok()
            .and_then(|m| usize::try_from(m.len()).ok())
            .unwrap_or(0);
        let ctx_chunks = (context_length as usize).div_ceil(32_768).max(1);
        weights
            .saturating_add(DRAFT_BASE_OVERHEAD)
            .saturating_add(ctx_chunks.saturating_mul(DRAFT_PER_32K_OVERHEAD))
    });
    let base_margin = if low_vram_discrete {
        LOW_VRAM_MARGIN
    } else {
        DEFAULT_VRAM_MARGIN
    };
    let mut margins =
        vec![base_margin.saturating_add(draft_reserve); llama_cpp_2::max_devices().max(1)];

    {
        // common_fit_params temporarily swaps the global llama logger.
        let _guard = FIT_LOCK.lock().unwrap_or_else(PoisonError::into_inner);
        let fitted = Pin::new(&mut main_params).fit_params(
            path_cstr.as_c_str(),
            &mut cparams,
            &mut margins,
            context_length,
            None,
            GGML_LOG_LEVEL_ERROR,
        );
        if let Err(err) = fitted {
            return Err(match err {
                FitError::Failure => error(
                    LlamaErrorKind::OutOfMemory,
                    "Model does not fit available device memory",
                ),
                FitError::Error => log::failure("Fit model parameters", LlamaErrorKind::BadFile),
            });
        }
        log::clear();
    }
    cancel.check()?;
    Ok(PreparedLoad {
        main: main_params,
        draft: draft_path.map(|_| gpu_params()).transpose()?,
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
        .unwrap_or(16);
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
    draft_block_size: Option<usize>,
) -> (LlamaContextParams, u32) {
    let (pooling, sequences, batch, ubatch) = match kind {
        Kind::Generation => (
            LlamaPoolingType::None,
            1,
            PROMPT_BATCH as u32,
            PROMPT_BATCH as u32,
        ),
        // A pooled sequence must fit in one ubatch.
        Kind::Embedding => (
            LlamaPoolingType::Last,
            POOLED_SEQUENCES,
            context_length,
            context_length,
        ),
        Kind::Reranking => (
            LlamaPoolingType::Rank,
            POOLED_SEQUENCES,
            context_length,
            context_length,
        ),
    };
    let batch = batch.min(context_length);
    let ubatch = ubatch.min(batch);
    let threads = threads();
    let n_rs_seq =
        draft_block_size.map_or(0, |size| (size as u32).max(8).min(batch.saturating_sub(1)));
    let kv_type = kv_cache_type(kind);
    let params = LlamaContextParams::default()
        .with_n_ctx(NonZeroU32::new(context_length))
        .with_n_batch(batch)
        .with_n_ubatch(ubatch)
        .with_n_seq_max(sequences as u32)
        .with_n_rs_seq(n_rs_seq)
        .with_kv_unified(kind != Kind::Generation)
        .with_type_k(kv_type)
        .with_type_v(kv_type)
        .with_n_threads(threads)
        .with_n_threads_batch(threads)
        .with_embeddings(kind != Kind::Generation)
        .with_pooling_type(pooling);
    (params, ubatch)
}

impl<'model> Session<'model> {
    pub fn new(
        model: &'model LlamaModel,
        draft_model: Option<&'model LlamaModel>,
        context_length: u32,
        cancel: &Cancel,
    ) -> Result<Self> {
        let kind = model_kind(model)?;
        let draft_spec = draft_model
            .map(|draft| validate_draft(kind, draft))
            .transpose()?;
        let context_length = clamp_context_length(
            context_length,
            model.n_ctx_train(),
            draft_spec.as_ref().map(|spec| spec.model.n_ctx_train()),
        );
        let (params, ubatch) = build_context_params(
            kind,
            context_length,
            draft_spec.as_ref().map(|spec| spec.block_size),
        );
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
                Some(Draft {
                    context: draft_context,
                    ubatch: ubatch as usize,
                    block_size: spec.block_size,
                    selector_top_k: spec.selector_top_k,
                    mask: spec.mask,
                })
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
            session.inject_draft(0, 1)?;
            session.context.synchronize();
            if let Some(draft) = &mut session.draft {
                draft.context.synchronize();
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

    /// Injects the first `count` target feature rows from the last decode into the draft KV cache.
    pub fn inject_draft(&mut self, start: usize, count: usize) -> Result<()> {
        if count == 0 {
            return Ok(());
        }
        let Some(draft) = &mut self.draft else {
            return Ok(());
        };
        let rejected = |e: &dyn std::fmt::Display| error(LlamaErrorKind::Native, e.to_string());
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
        Ok(())
    }

    pub fn reset(&mut self) {
        self.history.clear();
        self.checkpoints.clear();
        self.context.clear_kv_cache();
        if let Some(draft) = &mut self.draft {
            draft.context.clear_kv_cache();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn architecture_classification_allows_qwen3_generation_without_hijacking_retrieval() {
        assert_eq!(classify_model("qwen3", Some("3")), Some(Kind::Embedding));
        assert_eq!(classify_model("qwen3", Some("4")), Some(Kind::Reranking));
        assert_eq!(classify_model("qwen3", None), Some(Kind::Generation));
        assert_eq!(classify_model("qwen3", Some("0")), Some(Kind::Generation));
        assert_eq!(classify_model("qwen3moe", None), Some(Kind::Generation));
        assert_eq!(classify_model("qwen3moe", Some("3")), None);
        assert_eq!(classify_model("qwen35", None), Some(Kind::Generation));
        assert_eq!(classify_model("qwen35moe", None), Some(Kind::Generation));
        assert_eq!(classify_model("qwen4exp", None), Some(Kind::Generation));
        assert_eq!(classify_model("llama", None), None);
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
