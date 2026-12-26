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
    std::thread::available_parallelism()
        .map_or(4, |n| n.get() as i32)
        .clamp(4, 10)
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

pub fn load(
    path: &str,
    cancel: &Cancel,
    mut progress: impl FnMut(f32) -> bool + 'static,
) -> Result<LlamaModel> {
    cancel.check()?;
    check_files(path)?;
    let loading = cancel.clone();
    let mut reported = -1;
    let params = LlamaModelParams::default().with_progress_callback(move |value| {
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

impl<'model> Session<'model> {
    pub fn new(
        model: &'model LlamaModel,
        draft_model: Option<&'model LlamaModel>,
        context_length: u32,
        cancel: &Cancel,
    ) -> Result<Self> {
        let architecture = model
            .meta_val_str("general.architecture")
            .unwrap_or_default();
        let pooling = model.meta_val_str(&format!("{architecture}.pooling_type"));
        let Some(kind) = classify_model(&architecture, pooling.ok().as_deref()) else {
            return Err(error(
                LlamaErrorKind::UnsupportedModel,
                format!("Unsupported architecture {architecture}"),
            ));
        };
        let draft_spec = draft_model
            .map(|draft| validate_draft(kind, draft))
            .transpose()?;
        let context_length = clamp_context_length(
            context_length,
            model.n_ctx_train(),
            draft_spec.as_ref().map(|spec| spec.model.n_ctx_train()),
        );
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
        let n_rs_seq = draft_spec.as_ref().map_or(0, |spec| {
            (spec.block_size as u32).max(8).min(batch.saturating_sub(1))
        });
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
            // Fault mmap weight pages and compile Metal pipelines before the first prompt.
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

    /// Metal reports command-buffer OOM via the log once the GPU synchronizes.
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

/// A file in the directory that `QWEN_MODELS` names.
#[cfg(test)]
pub fn model_path(name: &str) -> String {
    let dir = std::env::var("QWEN_MODELS").expect("QWEN_MODELS is not set");
    format!("{dir}/{name}")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn thread_budget_stays_within_bounds() {
        let count = threads();
        assert!((4..=10).contains(&count), "threads() returned {count}");
    }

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

    #[test]
    fn kv_cache_quantizes_generation_and_keeps_retrieval_f16() {
        assert_eq!(kv_cache_type(Kind::Generation), KvCacheType::Q8_0);
        assert_eq!(kv_cache_type(Kind::Embedding), KvCacheType::F16);
        assert_eq!(kv_cache_type(Kind::Reranking), KvCacheType::F16);
    }

    #[test]
    #[ignore = "needs QWEN_MODELS and Metal"]
    fn large_context_allocation_succeeds_on_local_models() {
        let cancel = Cancel::for_test(tokio_util::sync::CancellationToken::new());

        let m4 = load(&model_path("Qwen3.5-4B-Q4_K_M.gguf"), &cancel, |_| true).unwrap();
        let s4 = Session::new(&m4, None, 131_072, &cancel).unwrap();
        assert_eq!(s4.context_length, 131_072);
        drop(s4);
        drop(m4);

        let m27 = load(&model_path("Qwen3.8-27B-UD-Q4_K_M.gguf"), &cancel, |_| true).unwrap();
        let d27 = load(
            &model_path("Qwen3.8-27B-DFlash2-Q4_K_M.gguf"),
            &cancel,
            |_| true,
        )
        .unwrap();
        let s27 = Session::new(&m27, Some(&d27), 65_536, &cancel).unwrap();
        assert_eq!(s27.context_length, 65_536);
        drop(s27);
        drop(d27);
        drop(m27);
    }
}
