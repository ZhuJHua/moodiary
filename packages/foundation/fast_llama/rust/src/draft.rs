use llama_cpp_2::context::LlamaContext;
use llama_cpp_2::context::params::LlamaAttentionType;
use llama_cpp_2::llama_batch::LlamaBatchExt;
use llama_cpp_2::model::LlamaModel;
use llama_cpp_2::token::LlamaToken;

use crate::api::llama::LlamaErrorKind;
use crate::generation::{Rng, TEMP, TOP_K};
use crate::log;
use crate::session::{
    BACKEND, DraftSpec, decode_batch, draft_context_params, mtp_context_params, push_token,
};
use crate::worker::{Cancel, Result, error, native};

/// Target rows of one MTP round: the pending token and one draft. Longer drafts slow MoE models on
/// natural prose and increase cache misses.
pub const MTP_SPAN: usize = 2;
/// The head must rate its draft at least this likely.
const MTP_P_MIN: f32 = 0.25;
/// Tokens that may wait to be decoded together with the next MTP draft, which saves a decode per round.
const MTP_QUEUE_MAX: usize = 16;

pub type TokenProbs = Vec<(LlamaToken, f32)>;

pub enum Draft<'model> {
    Dflash(DflashDraft<'model>),
    Mtp(MtpDraft<'model>),
}

impl Draft<'_> {
    /// Drafts tokens to follow `anchor` at `pos`. Sampled drafts come with their distributions.
    pub fn propose(
        &mut self,
        anchor: LlamaToken,
        pos: usize,
        remaining: usize,
        greedy: bool,
        rng: &mut Rng,
    ) -> Result<(Vec<LlamaToken>, Vec<TokenProbs>)> {
        if remaining == 1 {
            return Ok(Default::default());
        }
        match self {
            Draft::Dflash(draft) => {
                let count = (draft.block_size - 1).min(remaining - 1);
                draft.propose(anchor, pos, count, greedy, rng)
            }
            Draft::Mtp(draft) => {
                debug_assert_eq!(draft.states.end(), pos);
                draft.propose(anchor, greedy, rng)
            }
        }
    }

    /// Takes in the `tokens` that `target` just decoded from `start` on.
    pub fn advance(
        &mut self,
        target: &mut LlamaContext<'_>,
        tokens: &[LlamaToken],
        start: usize,
    ) -> Result<()> {
        match self {
            Draft::Dflash(draft) => draft.advance(tokens.len(), start),
            Draft::Mtp(draft) => draft.advance(target, tokens, start),
        }
    }

    /// Drops the tokens from `keep` on. `saved` is what `state` returned at `keep`.
    pub fn truncate(&mut self, keep: usize, saved: Option<&[f32]>) {
        match self {
            Draft::Dflash(draft) => trim(&mut draft.context, keep),
            Draft::Mtp(draft) => {
                if draft.states.truncate(keep, saved) {
                    trim(&mut draft.context, keep);
                }
            }
        }
    }

    pub fn clear(&mut self) {
        match self {
            Draft::Dflash(draft) => draft.context.clear_kv_cache(),
            Draft::Mtp(draft) => {
                draft.context.clear_kv_cache();
                draft.states.clear();
            }
        }
    }

    /// Waits for all work, including what the draft held back.
    pub fn finish(&mut self) -> Result<()> {
        match self {
            Draft::Dflash(draft) => draft.context.synchronize(),
            Draft::Mtp(draft) => {
                draft.catch_up(None)?;
                draft.context.synchronize();
            }
        }
        Ok(())
    }

    /// What a checkpoint must keep for `truncate`, besides the draft context.
    pub fn state(&self) -> Option<Vec<f32>> {
        match self {
            Draft::Dflash(_) => None,
            Draft::Mtp(draft) => Some(draft.states.pending.clone()),
        }
    }
}

/// Clears the whole context when it cannot drop only the tokens from `keep` on.
fn trim(context: &mut LlamaContext<'_>, keep: usize) {
    let pos_min = context.kv_cache_seq_pos_min(0);
    if (pos_min >= 0 && (keep as i32) < pos_min)
        || context.kv_cache_seq_rm(0, Some(keep as u32), None).is_err()
    {
        context.clear_kv_cache();
    }
}

pub struct DflashDraft<'model> {
    context: LlamaContext<'model>,
    block_size: usize,
    selector_top_k: usize,
    mask: LlamaToken,
}

impl<'model> DflashDraft<'model> {
    pub fn new(
        spec: &DraftSpec<'model>,
        target: &mut LlamaContext<'model>,
        context_length: u32,
        cancel: &Cancel,
    ) -> Result<Self> {
        for &layer in spec.layer_ids {
            target.set_embeddings_layer_inp(layer as u32, true);
        }
        target.set_embeddings_layer_inp_dev(true);
        let params = draft_context_params(context_length, target.n_ubatch())
            .with_swa_full(false)
            .with_attention_type(LlamaAttentionType::NonCausal);
        let mut context = spec
            .model
            .new_context_with_ctx_other(&BACKEND, params, target)
            .map_err(|_| log::failure("Create draft context", LlamaErrorKind::Native))?;
        cancel.check()?;
        if !context.supports_embedding_rows() {
            return Err(error(
                LlamaErrorKind::UnsupportedModel,
                "Draft context does not support target device feature rows",
            ));
        }
        context.set_embeddings_nextn(true, false);
        Ok(Self {
            context,
            block_size: spec.block_size,
            selector_top_k: spec.selector_top_k,
            mask: spec.mask,
        })
    }

    fn propose(
        &mut self,
        anchor: LlamaToken,
        pos: usize,
        count: usize,
        greedy: bool,
        rng: &mut Rng,
    ) -> Result<(Vec<LlamaToken>, Vec<TokenProbs>)> {
        let mut batch = LlamaBatchExt::new(&mut self.context);
        push_token(&mut batch, 0, anchor, pos)?;
        for i in 1..=count {
            push_token(&mut batch, 0, self.mask, pos + i)?;
        }
        decode_batch(batch, "Decode draft block")?;

        let top_k = self.selector_top_k;
        let mut tokens = Vec::with_capacity(count);
        let mut probs = Vec::with_capacity(if greedy { 0 } else { count });
        let mut predecessor = 0;
        for i in 1..=count {
            let row = self
                .context
                .embeddings_nextn_ith(i as i32)
                .map_err(native)?;
            if i == 1 && log::out_of_memory() {
                return Err(log::failure("Decode draft block", LlamaErrorKind::Native));
            }
            let ids = row[..top_k].iter().map(|&id| LlamaToken(id as i32));
            let start = top_k + predecessor * top_k;
            let scores = &row[start..start + top_k];
            if greedy {
                predecessor = argmax(scores);
            } else {
                let scored = ids.zip(scores.iter().copied()).collect();
                let (picked, step_probs) = sample_softmax(scored, rng);
                predecessor = picked;
                probs.push(step_probs);
            }
            tokens.push(LlamaToken(row[predecessor] as i32));
        }
        self.context
            .kv_cache_seq_rm(0, Some(pos as u32), None)
            .map_err(native)?;
        Ok((tokens, probs))
    }

    fn advance(&mut self, count: usize, start: usize) -> Result<()> {
        let mut batch = LlamaBatchExt::new(&mut self.context);
        for row in 0..count {
            let index = batch.add_embedding_row(0, row as i32).map_err(native)?;
            let p = (start + row) as i32;
            batch.set_positions(index, [p, p, p, 0]).map_err(native)?;
        }
        decode_batch(batch, "Decode draft features")
    }
}

/// Drafts with the MTP head built into the target model.
pub struct MtpDraft<'model> {
    context: LlamaContext<'model>,
    /// Whether the head reads the target's states on the device instead of through the host.
    dev_rows: bool,
    states: MtpStates,
}

impl<'model> MtpDraft<'model> {
    /// Returns `None` if there is no memory for the head's context: drafting is optional.
    pub fn new(
        model: &'model LlamaModel,
        target: &mut LlamaContext<'model>,
        context_length: u32,
        cancel: &Cancel,
    ) -> Result<Option<Self>> {
        target.set_embeddings_nextn(true, false);
        let params = mtp_context_params(context_length, target.n_ubatch());
        let Ok(mut context) = model.new_context_with_ctx_other(&BACKEND, params, target) else {
            target.set_embeddings_nextn(false, false);
            log::clear();
            return Ok(None);
        };
        cancel.check()?;
        // SAFETY: `Session` drops its draft before the target; both run on one worker thread.
        let dev_rows = target.set_embeddings_nextn_dev(true).is_ok()
            && unsafe { context.set_context_state_source(target) }.is_ok();
        if !dev_rows {
            context.clear_context_state_source();
            let _ = target.set_embeddings_nextn_dev(false);
        }
        let width = usize::try_from(model.n_embd_out()).unwrap_or(0);
        Ok(Some(Self {
            context,
            dev_rows,
            states: MtpStates {
                synced: 0,
                queue: Vec::new(),
                pending: vec![0.0; width],
            },
        }))
    }

    fn propose(
        &mut self,
        anchor: LlamaToken,
        greedy: bool,
        rng: &mut Rng,
    ) -> Result<(Vec<LlamaToken>, Vec<TokenProbs>)> {
        let index = self.catch_up(Some(anchor))?;
        let logits = self.context.logits_ith(index);
        if log::out_of_memory() {
            return Err(log::failure("Decode MTP draft", LlamaErrorKind::Native));
        }
        let best = argmax(logits);
        if !top_prob_meets_min(logits, logits[best]) {
            return Ok(Default::default());
        }
        if greedy {
            return Ok((vec![LlamaToken(best as i32)], Vec::new()));
        }
        let (picked, probs) = sample_softmax(top_k(logits, TOP_K as usize), rng);
        Ok((vec![probs[picked].0], vec![probs]))
    }

    fn advance(
        &mut self,
        target: &mut LlamaContext<'_>,
        tokens: &[LlamaToken],
        start: usize,
    ) -> Result<()> {
        let width = self.states.pending.len();
        if self.states.queue.len() + tokens.len() <= MTP_QUEUE_MAX {
            let mut rows = vec![0.0; tokens.len() * width];
            read_states(target, self.dev_rows, 0, width, &mut rows)?;
            // Drafting already decoded the first token.
            let known = self.states.end() - start;
            for (i, (&token, row)) in tokens.iter().zip(rows.chunks_exact(width)).enumerate() {
                let before = std::mem::replace(&mut self.states.pending, row.to_vec());
                if i >= known {
                    self.states.queue.push((token, before));
                }
            }
            return Ok(());
        }

        self.catch_up(None)?;
        // A batch cannot mix host states and device rows, so `pending` goes to the spare row.
        let spare = target.n_batch();
        if self.dev_rows {
            target
                .set_embeddings_nextn_rows(spare, &self.states.pending)
                .map_err(native)?;
        }
        let mut batch = LlamaBatchExt::new(&mut self.context);
        for (i, &token) in tokens.iter().enumerate() {
            let index = push_token(&mut batch, 0, token, start + i)?;
            let before = i.checked_sub(1).map(|row| row as i32);
            if self.dev_rows {
                batch
                    .set_embedding_state_row(index, before.unwrap_or(spare as i32))
                    .map_err(native)?;
            } else {
                let state = match before {
                    Some(row) => target.embeddings_nextn_ith(row).map_err(native)?,
                    None => &self.states.pending,
                };
                batch.set_embedding_state(index, state).map_err(native)?;
            }
        }
        decode_batch(batch, "Decode MTP catch-up")?;
        let last = tokens.len() - 1;
        read_states(target, self.dev_rows, last, width, &mut self.states.pending)?;
        self.states.synced = start + tokens.len();
        Ok(())
    }

    /// Decodes the queue, then `anchor` if given. Returns the batch index of `anchor`.
    fn catch_up(&mut self, anchor: Option<LlamaToken>) -> Result<i32> {
        let states = &mut self.states;
        if states.queue.is_empty() && anchor.is_none() {
            return Ok(0);
        }
        let queued = states.queue.iter().map(|(token, state)| (*token, state));
        let mut index = 0;
        let mut position = states.synced;
        let mut batch = LlamaBatchExt::new(&mut self.context);
        for (token, state) in queued.chain(anchor.map(|token| (token, &states.pending))) {
            index = push_token(&mut batch, 0, token, position)?;
            batch.set_embedding_state(index, state).map_err(native)?;
            position += 1;
        }
        if anchor.is_some() {
            batch.set_output_logits(index, true).map_err(native)?;
        }
        decode_batch(batch, "Decode MTP draft")?;
        states.synced = position;
        states.queue.clear();
        Ok(index)
    }
}

/// Copies the target's states from row `first` on until `output` is full.
fn read_states(
    target: &LlamaContext<'_>,
    dev_rows: bool,
    first: usize,
    width: usize,
    output: &mut [f32],
) -> Result<()> {
    if dev_rows {
        return target
            .embeddings_nextn_rows(first as u32, output)
            .map_err(native);
    }
    for (i, row) in output.chunks_exact_mut(width).enumerate() {
        let state = target
            .embeddings_nextn_ith((first + i) as i32)
            .map_err(native)?;
        row.copy_from_slice(state);
    }
    Ok(())
}

/// The head reads each token together with the target's state before it.
struct MtpStates {
    /// Tokens the draft context holds.
    synced: usize,
    /// Tokens after those that are not decoded yet, each with the state before it.
    queue: Vec<(LlamaToken, Vec<f32>)>,
    /// State before the next token.
    pending: Vec<f32>,
}

impl MtpStates {
    /// Matches the length of the session's history between two rounds.
    fn end(&self) -> usize {
        self.synced + self.queue.len()
    }

    /// Drops the tokens from `keep` on. Returns whether the draft context holds some of them.
    fn truncate(&mut self, keep: usize, saved: Option<&[f32]>) -> bool {
        if keep < self.synced {
            self.synced = keep;
            self.queue.clear();
            match saved {
                Some(saved) => self.pending.copy_from_slice(saved),
                None => self.pending.fill(0.0),
            }
            return true;
        }
        let queued = (keep - self.synced).min(self.queue.len());
        if let Some((_, state)) = self.queue.drain(queued..).next() {
            self.pending = state;
        }
        false
    }

    fn clear(&mut self) {
        self.synced = 0;
        self.queue.clear();
        self.pending.fill(0.0);
    }
}

fn top_prob_meets_min(logits: &[f32], max_logit: f32) -> bool {
    if !max_logit.is_finite() {
        return false;
    }
    // Terms below `max_logit - 18` contribute at most ~1.5e-8 each (< 0.004 across a 250K vocab).
    let cutoff = max_logit - 18.0;
    let mut sum = 0.0_f32;
    for &x in logits {
        if x > cutoff {
            sum += (x - max_logit).exp();
            if sum > 1.0 / MTP_P_MIN {
                return false;
            }
        }
    }
    true
}

/// The `count` best tokens with their logits, in no particular order.
fn top_k(logits: &[f32], count: usize) -> TokenProbs {
    let mut top: TokenProbs = Vec::with_capacity(count);
    let mut min_pos = 0;
    let mut min_val = f32::INFINITY;
    for (id, &val) in logits.iter().enumerate() {
        if top.len() < count {
            if val < min_val {
                min_val = val;
                min_pos = top.len();
            }
            top.push((LlamaToken(id as i32), val));
        } else if val > min_val {
            top[min_pos] = (LlamaToken(id as i32), val);
            min_pos = 0;
            min_val = top[0].1;
            for (j, &(_, v)) in top.iter().enumerate().skip(1) {
                if v < min_val {
                    min_val = v;
                    min_pos = j;
                }
            }
        }
    }
    top
}

fn argmax(scores: &[f32]) -> usize {
    let mut best = 0;
    for (k, &score) in scores.iter().enumerate().skip(1) {
        if score > scores[best] {
            best = k;
        }
    }
    best
}

/// Samples one of the scored tokens at `TEMP`. Returns its index and the distribution.
fn sample_softmax(mut scored: TokenProbs, rng: &mut Rng) -> (usize, TokenProbs) {
    let best = (1..scored.len()).fold(0, |best, k| {
        if scored[k].1 > scored[best].1 {
            k
        } else {
            best
        }
    });
    let max = scored[best].1;
    let mut sum = 0.0_f32;
    for (_, value) in &mut scored {
        *value = ((*value - max) / TEMP).exp();
        sum += *value;
    }
    for (_, value) in &mut scored {
        *value /= sum;
    }
    let mut draw = rng.next_f32();
    let picked = scored.iter().position(|&(_, p)| {
        draw -= p;
        draw < 0.0
    });
    (picked.unwrap_or(best), scored)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn truncating_mtp_states_restores_the_state_before_the_next_token() {
        let mut states = MtpStates {
            synced: 10,
            queue: vec![
                (LlamaToken(10), vec![9.0]),
                (LlamaToken(11), vec![10.0]),
                (LlamaToken(12), vec![11.0]),
            ],
            pending: vec![12.0],
        };
        assert!(!states.truncate(11, None));
        assert_eq!((states.end(), states.pending[0]), (11, 10.0));
        assert!(!states.truncate(11, None));
        assert_eq!((states.end(), states.pending[0]), (11, 10.0));
        assert!(!states.truncate(10, None));
        assert_eq!((states.end(), states.pending[0]), (10, 9.0));
        // The draft context holds the tokens from here on.
        assert!(states.truncate(6, Some(&[5.0])));
        assert_eq!((states.end(), states.pending[0]), (6, 5.0));
        assert!(states.truncate(3, None));
        assert_eq!((states.end(), states.pending[0]), (3, 0.0));
    }

    #[test]
    fn top_prob_threshold_accepts_peaked_and_rejects_flat_or_non_finite_logits() {
        assert!(top_prob_meets_min(&[0.0, 4.0, 0.0, 0.0], 4.0));
        // Five equal logits give p_top = 0.20 < 0.25.
        assert!(!top_prob_meets_min(&[1.0; 5], 1.0));
        // Four equal logits give p_top = 0.25 >= 0.25.
        assert!(top_prob_meets_min(&[1.0; 4], 1.0));
        assert!(!top_prob_meets_min(&[f32::NAN, 1.0], f32::NAN));
        assert!(!top_prob_meets_min(&[f32::INFINITY, 1.0], f32::INFINITY));
    }

    #[test]
    fn sampling_the_top_tokens_returns_their_normalized_distribution() {
        let logits = [-20.0, 5.0, 4.0, 3.0, -20.0, -20.0];
        let mut rng = Rng(0xfeed_face_cafe_beef);
        let (picked, dist) = sample_softmax(top_k(&logits, 3), &mut rng);
        assert!(picked < dist.len());
        let sum: f32 = dist.iter().map(|&(_, p)| p).sum();
        assert!((sum - 1.0).abs() < 1e-5, "sum={sum}");
        let mut ids: Vec<i32> = dist.iter().map(|&(id, _)| id.0).collect();
        ids.sort_unstable();
        assert_eq!(ids, vec![1, 2, 3]);
    }
}
