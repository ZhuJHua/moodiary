use flutter_rust_bridge::frb;

use crate::api::cancel::CancelToken;
use crate::frb_generated::StreamSink;
use crate::hardware;
use crate::worker::Worker;

#[derive(Clone, Debug)]
pub struct HardwareInfo {
    pub ram_bytes: u64,
    pub vram_bytes: u64,
    pub unified: bool,
}

/// Returns Windows RAM and Vulkan GPU memory, or `None` elsewhere or if unsupported.
pub fn probe_hardware() -> Option<HardwareInfo> {
    hardware::probe()
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum LlamaErrorKind {
    MissingFile,
    BadFile,
    UnsupportedModel,
    OutOfMemory,
    ContextOverflow,
    InvalidRequest,
    Cancelled,
    Disposed,
    Native,
}

#[frb(dart_code = "
  @override
  String toString() => 'LlamaError(${kind.name}): $message';
")]
#[derive(Clone, Debug)]
pub struct LlamaError {
    pub kind: LlamaErrorKind,
    pub message: String,
}

/// Control tokens are recognized only in `special` parts.
pub struct PromptPart {
    pub text: String,
    pub special: bool,
}

#[derive(Clone)]
pub enum GenerationEvent {
    Progress {
        processed: u32,
        total: u32,
    },
    Text {
        text: String,
    },
    Finished {
        prompt_tokens: u32,
        generated_tokens: u32,
        /// Stopped by the token limit rather than by the model.
        truncated: bool,
    },
    Failed {
        error: LlamaError,
    },
}

/// A loaded model. Its calls run one at a time, in order.
#[frb(opaque)]
pub struct LlamaModel {
    worker: Worker,
}

impl LlamaModel {
    pub async fn load(
        path: String,
        draft_path: Option<String>,
        context_length: u32,
        cancel: &CancelToken,
        progress: Option<StreamSink<f32>>,
    ) -> Result<LlamaModel, LlamaError> {
        let worker = Worker::open(
            path,
            draft_path,
            context_length,
            cancel.inner.clone(),
            move |value| progress.as_ref().is_none_or(|sink| sink.add(value).is_ok()),
        )
        .await?;
        Ok(LlamaModel { worker })
    }

    pub async fn count_tokens(
        &self,
        prompt: Vec<PromptPart>,
        cancel: &CancelToken,
    ) -> Result<u32, LlamaError> {
        self.worker
            .run(&cancel.inner, move |session, _| {
                Ok(session.tokenize(&prompt).ids.len() as u32)
            })
            .await
    }

    pub async fn generate(
        &self,
        sink: StreamSink<GenerationEvent>,
        prompt: Vec<PromptPart>,
        max_tokens: u32,
        greedy: bool,
        cancel: &CancelToken,
    ) {
        let events = sink.clone();
        let result = self
            .worker
            .run(&cancel.inner, move |session, cancel| {
                session.generate(&prompt, max_tokens as usize, greedy, cancel, &|event| {
                    events.add(event).is_ok()
                })
            })
            .await;
        let _ = sink.add(result.unwrap_or_else(|error| GenerationEvent::Failed { error }));
    }

    /// Unit vectors in the order of `texts`.
    pub async fn embed(
        &self,
        texts: Vec<String>,
        cancel: &CancelToken,
    ) -> Result<Vec<Vec<f32>>, LlamaError> {
        self.worker
            .run(&cancel.inner, move |session, cancel| {
                session.embed(&texts, cancel)
            })
            .await
    }

    /// Truncates each document so that its whole prompt fits in `budget` tokens.
    pub async fn rerank(
        &self,
        query: String,
        documents: Vec<String>,
        budget: u32,
        cancel: &CancelToken,
    ) -> Result<Vec<f32>, LlamaError> {
        self.worker
            .run(&cancel.inner, move |session, cancel| {
                session.rerank(&query, &documents, budget as usize, cancel)
            })
            .await
    }

    /// Cancels outstanding calls and returns once the model's memory is free.
    pub async fn close(&self) {
        self.worker.close().await;
    }
}
