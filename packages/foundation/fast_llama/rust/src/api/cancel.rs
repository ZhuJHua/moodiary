use flutter_rust_bridge::frb;
use tokio_util::sync::CancellationToken;

#[frb(opaque)]
pub struct CancelToken {
    pub(crate) inner: CancellationToken,
}

impl CancelToken {
    #[frb(sync)]
    #[allow(clippy::new_without_default)]
    pub fn new() -> CancelToken {
        CancelToken {
            inner: CancellationToken::new(),
        }
    }

    #[frb(sync)]
    pub fn cancel(&self) {
        self.inner.cancel();
    }
}
