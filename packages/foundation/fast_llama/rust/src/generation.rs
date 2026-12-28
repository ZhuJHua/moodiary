use std::sync::atomic::{AtomicU64, Ordering};
use std::time::{SystemTime, UNIX_EPOCH};

use llama_cpp_2::context::session::{LlamaStateSeqFlags, SeqState};
use llama_cpp_2::sampling::LlamaSampler;
use llama_cpp_2::token::LlamaToken;
use llama_cpp_2::token::data::LlamaTokenData;
use llama_cpp_2::token::data_array::LlamaTokenDataArray;

use crate::api::llama::{GenerationEvent, LlamaErrorKind, PromptPart};
use crate::draft::Draft;
use crate::session::{Checkpoint, Kind, Output, PROMPT_BATCH, Session};
use crate::text::TextDecoder;
use crate::worker::{Cancel, Result, error};

const MAX_CHECKPOINTS: usize = 4;
const MAX_CHECKPOINT_BYTES: usize = 256 * 1024 * 1024;

pub const TOP_K: i32 = 20;
const TOP_P: f32 = 0.95;
const MIN_P: f32 = 0.05;
pub const TEMP: f32 = 0.7;
const PENALTY_LAST_N: i32 = 64;
const PRESENCE_PENALTY: f32 = 0.4;

pub struct Rng(pub u64);

impl Rng {
    fn next_u64(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        z ^ (z >> 31)
    }

    /// Uniform float in `[0.0, 1.0)`.
    pub fn next_f32(&mut self) -> f32 {
        ((self.next_u64() >> 40) as f32) * (1.0 / ((1_u32 << 24) as f32))
    }
}

fn next_seed() -> u64 {
    static COUNTER: AtomicU64 = AtomicU64::new(1);
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_nanos() as u64);
    let mut rng = Rng(nanos.wrapping_add(COUNTER.fetch_add(1, Ordering::Relaxed)));
    rng.next_u64()
}

fn build_sampler(greedy: bool, n_vocab: i32, seed: u32) -> LlamaSampler {
    if greedy {
        LlamaSampler::greedy()
    } else {
        LlamaSampler::chain_simple([
            LlamaSampler::penalties(n_vocab, PENALTY_LAST_N, 1.0, 0.0, PRESENCE_PENALTY),
            LlamaSampler::top_k(TOP_K),
            LlamaSampler::top_p(TOP_P, 1),
            LlamaSampler::min_p(MIN_P, 1),
            LlamaSampler::temp(TEMP),
            LlamaSampler::dist(seed),
        ])
    }
}

fn prob_of(dist: &[(LlamaToken, f32)], token: LlamaToken) -> f32 {
    dist.iter()
        .find_map(|&(id, p)| (id == token).then_some(p))
        .unwrap_or(0.0)
}

/// Accepts `draft` with `min(1, p_target(draft) / p_draft(draft))`, else resamples `(p_target - p_draft)_+`.
fn reject_or_resample(
    target: &[LlamaTokenData],
    fallback: LlamaToken,
    draft: LlamaToken,
    draft_q: &[(LlamaToken, f32)],
    rng: &mut Rng,
) -> (bool, LlamaToken) {
    let q_x = prob_of(draft_q, draft);
    let p_x = target
        .iter()
        .find_map(|e| (e.id() == draft).then(|| e.p()))
        .unwrap_or(0.0);
    if q_x > 0.0 && (p_x >= q_x || rng.next_f32() < p_x / q_x) {
        return (true, draft);
    }

    let mut residual = Vec::with_capacity(target.len());
    let mut sum = 0.0_f32;
    for entry in target {
        let r = entry.p() - prob_of(draft_q, entry.id());
        if r > 0.0 {
            residual.push((entry.id(), r));
            sum += r;
        }
    }
    if sum <= 0.0 {
        return (false, fallback);
    }
    let mut draw = rng.next_f32() * sum;
    let mut chosen = residual[residual.len() - 1].0;
    for &(id, r) in &residual {
        draw -= r;
        if draw <= 0.0 {
            chosen = id;
            break;
        }
    }
    (false, chosen)
}

fn refill_candidates(candidates: &mut LlamaTokenDataArray, logits: &[f32]) {
    candidates.data.clear();
    candidates.data.extend(
        (0_i32..)
            .zip(logits)
            .map(|(id, &logit)| LlamaTokenData::new(LlamaToken(id), logit, 0.0)),
    );
    candidates.selected = None;
    candidates.sorted = false;
}

fn prompt_boundaries(
    total: usize,
    user_turns: &[usize],
    assistant_turn: Option<usize>,
) -> Vec<usize> {
    let end = assistant_turn
        .filter(|&at| at < total)
        .unwrap_or_else(|| total.saturating_sub(1));
    // The first user turn ends the shared system and tool prefix.
    let mut boundaries = vec![end];
    boundaries.extend(user_turns.first());
    boundaries.extend(user_turns.last());
    boundaries
}

impl Session<'_> {
    /// Returns the closing event. `emit` returns false once nobody listens.
    pub fn generate(
        &mut self,
        prompt: &[PromptPart],
        max_tokens: usize,
        greedy: bool,
        cancel: &Cancel,
        emit: &dyn Fn(GenerationEvent) -> bool,
    ) -> Result<GenerationEvent> {
        self.expect(Kind::Generation)?;
        let prompt = self.tokenize(prompt);
        let ids = &prompt.ids;
        if ids.is_empty() {
            return Err(error(LlamaErrorKind::InvalidRequest, "Empty prompt"));
        }
        self.fits(ids.len() + max_tokens)?;
        let publish = |event| {
            if emit(event) {
                Ok(())
            } else {
                Err(error(LlamaErrorKind::Cancelled, "Nobody is listening"))
            }
        };

        self.rewind(ids);
        let boundaries = prompt_boundaries(ids.len(), &prompt.user_turns, prompt.assistant_turn);
        while self.history.len() < ids.len() {
            cancel.check()?;
            let start = self.history.len();
            let end = self.batch_end(start, ids.len(), &boundaries);
            let output = if end == ids.len() {
                Output::LastLogits
            } else {
                Output::None
            };
            self.decode(&[&ids[start..end]], start, output)?;
            self.advance_draft(&ids[start..end], start)?;
            self.history.extend(&ids[start..end]);
            if end < ids.len() {
                self.checkpoint(&boundaries);
            }
            publish(GenerationEvent::Progress {
                processed: end as u32,
                total: ids.len() as u32,
            })?;
        }

        let seed = next_seed();
        let mut sampler = build_sampler(greedy, self.vocab.n_tokens(), seed as u32);
        let mut decoder = TextDecoder::default();
        let (generated, truncated) = if max_tokens == 0 {
            self.context.synchronize();
            self.check_oom()?;
            (0, true)
        } else if self.draft.is_some() {
            self.generate_speculative(
                max_tokens,
                greedy,
                seed,
                &mut sampler,
                &mut decoder,
                cancel,
                &publish,
            )?
        } else {
            self.generate_standard(max_tokens, &mut sampler, &mut decoder, cancel, &publish)?
        };
        Ok(GenerationEvent::Finished {
            prompt_tokens: ids.len() as u32,
            generated_tokens: generated as u32,
            truncated,
        })
    }

    fn generate_standard(
        &mut self,
        max_tokens: usize,
        sampler: &mut LlamaSampler,
        decoder: &mut TextDecoder,
        cancel: &Cancel,
        publish: &dyn Fn(GenerationEvent) -> Result<()>,
    ) -> Result<(usize, bool)> {
        let mut generated = 0;
        let mut truncated = true;
        while generated < max_tokens {
            cancel.check()?;
            let token = sampler.sample(&self.context, -1);
            self.check_oom()?;
            if self.vocab.is_eog(token) {
                truncated = false;
                break;
            }
            generated += 1;
            self.emit(token, decoder, publish)?;
            if generated < max_tokens {
                self.decode(&[&[token]], self.history.len(), Output::LastLogits)?;
                self.history.push(token);
            }
        }
        Ok((generated, truncated))
    }

    #[allow(clippy::too_many_arguments)]
    fn generate_speculative(
        &mut self,
        max_tokens: usize,
        greedy: bool,
        seed: u64,
        sampler: &mut LlamaSampler,
        decoder: &mut TextDecoder,
        cancel: &Cancel,
        publish: &dyn Fn(GenerationEvent) -> Result<()>,
    ) -> Result<(usize, bool)> {
        cancel.check()?;
        let first = sampler.sample(&self.context, -1);
        self.check_oom()?;
        if self.vocab.is_eog(first) {
            return Ok((0, false));
        }
        let mut generated = 1;
        self.emit(first, decoder, publish)?;

        let mut pending = first;
        let mut truncated = true;
        let mut draft_rng = Rng(seed ^ 0x85eb_ca6b_c2b2_ae35);
        let mut verify_rng = Rng(seed ^ 0x27d4_eb2f_1656_67c5);
        let mut candidates = LlamaTokenDataArray::new(
            Vec::with_capacity(if greedy {
                0
            } else {
                self.vocab.n_tokens() as usize
            }),
            false,
        );
        let mut verify_batch = Vec::new();

        while generated < max_tokens {
            cancel.check()?;
            let n_past = self.history.len();
            let remaining = max_tokens - generated;
            let draft = self.draft.as_mut().expect("checked draft is Some");
            let (draft_tokens, draft_q) = draft
                .propose(pending, n_past, remaining, greedy, &mut draft_rng)
                .inspect_err(|_| self.reset())?;

            verify_batch.clear();
            verify_batch.push(pending);
            verify_batch.extend_from_slice(&draft_tokens);
            self.decode(&[&verify_batch], n_past, Output::AllLogits)?;

            let mut accepted = draft_tokens.len();
            let mut next_token = None;
            for (i, &drafted) in draft_tokens.iter().enumerate() {
                if greedy {
                    let target_token = sampler.sample(&self.context, i as i32);
                    if i == 0 {
                        self.check_oom()?;
                    }
                    if target_token != drafted || self.vocab.is_eog(target_token) {
                        accepted = i;
                        next_token = Some(target_token);
                        break;
                    }
                } else {
                    refill_candidates(&mut candidates, self.context.logits_ith(i as i32));
                    if i == 0 {
                        self.check_oom()?;
                    }
                    candidates.apply_sampler(sampler);
                    let fallback = candidates
                        .selected_token()
                        .expect("dist sampler selects a candidate");
                    let (ok, chosen) = reject_or_resample(
                        &candidates.data,
                        fallback,
                        drafted,
                        &draft_q[i],
                        &mut verify_rng,
                    );
                    sampler.accept(chosen);
                    if !ok || self.vocab.is_eog(chosen) {
                        accepted = i;
                        next_token = Some(chosen);
                        break;
                    }
                }
            }
            let next_token = match next_token {
                Some(token) => token,
                None => {
                    let token = sampler.sample(&self.context, accepted as i32);
                    if draft_tokens.is_empty() {
                        self.check_oom()?;
                    }
                    token
                }
            };

            let committed = 1 + accepted;
            self.advance_draft(&verify_batch[..committed], n_past)?;
            if accepted < draft_tokens.len()
                && self
                    .context
                    .kv_cache_seq_rm(0, Some((n_past + committed) as u32), None)
                    .is_err()
            {
                self.reset();
                return Err(error(
                    LlamaErrorKind::Native,
                    "Failed to roll back rejected speculative tokens",
                ));
            }
            self.history.push(pending);
            self.history.extend_from_slice(&draft_tokens[..accepted]);

            for &token in &draft_tokens[..accepted] {
                generated += 1;
                self.emit(token, decoder, publish)?;
            }

            if self.vocab.is_eog(next_token) {
                truncated = false;
                break;
            }
            generated += 1;
            self.emit(next_token, decoder, publish)?;
            pending = next_token;
        }
        Ok((generated, truncated))
    }

    fn emit(
        &self,
        token: LlamaToken,
        decoder: &mut TextDecoder,
        publish: &dyn Fn(GenerationEvent) -> Result<()>,
    ) -> Result<()> {
        let text = decoder.push(&self.vocab.token_to_piece(token, true, None));
        if text.is_empty() {
            return Ok(());
        }
        publish(GenerationEvent::Text { text })
    }

    fn batch_end(&self, start: usize, total: usize, boundaries: &[usize]) -> usize {
        let end = total.min(start + PROMPT_BATCH);
        if !self.model.is_hybrid() && !matches!(self.draft, Some(Draft::Mtp(_))) {
            return end;
        }
        // A checkpoint can only be taken between two batches.
        boundaries
            .iter()
            .copied()
            .filter(|&boundary| boundary > start)
            .fold(end, usize::min)
    }

    /// Drops the context after the prefix shared with `prompt`.
    fn rewind(&mut self, prompt: &[LlamaToken]) {
        let keep = shared_prefix(&self.history, prompt);
        self.checkpoints.retain(|&at, _| at <= keep);
        if keep == 0 {
            self.reset();
        } else if keep < self.history.len() && !self.truncate(keep) {
            self.restore_checkpoint();
        }
    }

    fn truncate(&mut self, keep: usize) -> bool {
        if self
            .context
            .kv_cache_seq_rm(0, Some(keep as u32), None)
            .is_err()
        {
            return false;
        }
        if let Some(draft) = &mut self.draft {
            let saved = self.checkpoints.get(&keep).and_then(|c| c.draft.as_deref());
            draft.truncate(keep, saved);
        }
        self.history.truncate(keep);
        true
    }

    /// Removing tokens does not rewind the recurrent state of a hybrid model.
    fn restore_checkpoint(&mut self) {
        let latest = self
            .checkpoints
            .iter()
            .rev()
            .find_map(|(&at, checkpoint)| Some((at, checkpoint.target.as_ref()?)));
        let restored = match latest {
            Some((at, state)) => self.context.state_seq_set(state, 0).is_ok() && self.truncate(at),
            None => false,
        };
        if !restored {
            self.reset();
        }
    }

    fn checkpoint(&mut self, boundaries: &[usize]) {
        let at = self.history.len();
        if !boundaries.contains(&at) || self.checkpoints.contains_key(&at) {
            return;
        }
        let checkpoint = Checkpoint {
            target: self.recurrent_state(),
            draft: self.draft.as_ref().and_then(Draft::state),
        };
        if checkpoint.target.is_none() && checkpoint.draft.is_none() {
            return;
        }
        // The first one ends the prefix that new chats share, so keep it.
        if self.checkpoints.len() == MAX_CHECKPOINTS
            && let Some(oldest) = self.checkpoints.keys().nth(1).copied()
        {
            self.checkpoints.remove(&oldest);
        }
        self.checkpoints.insert(at, checkpoint);
    }

    fn recurrent_state(&self) -> Option<SeqState> {
        let flags = LlamaStateSeqFlags::PARTIAL_ONLY;
        if !self.model.is_hybrid() {
            return None;
        }
        let size = self.context.state_seq_get_size_ext(0, flags);
        if size == 0 || size > MAX_CHECKPOINT_BYTES {
            return None;
        }
        self.context.state_seq_get(0, flags).ok()
    }
}

/// Leaves out the last prompt token: evaluating it yields the logits to sample from.
fn shared_prefix(previous: &[LlamaToken], prompt: &[LlamaToken]) -> usize {
    let candidates = &prompt[..prompt.len().saturating_sub(1)];
    previous
        .iter()
        .zip(candidates)
        .take_while(|(a, b)| a == b)
        .count()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn shared_prefix_leaves_a_token_to_evaluate() {
        let tokens = |ids: &[i32]| ids.iter().copied().map(LlamaToken::new).collect::<Vec<_>>();
        let shared = |a: &[i32], b: &[i32]| shared_prefix(&tokens(a), &tokens(b));
        assert_eq!(shared(&[1, 2, 3], &[1, 2, 4]), 2);
        assert_eq!(shared(&[1, 2], &[1, 2, 3]), 2);
        assert_eq!(shared(&[1, 2, 3], &[1, 2]), 1);
        assert_eq!(shared(&[1], &[2]), 0);
        assert_eq!(shared(&[], &[]), 0);
    }

    #[test]
    fn qwen35_boundary_sits_before_trailing_think_so_turn_two_retains_post_user_checkpoint() {
        let tokens = |ids: &[i32]| ids.iter().copied().map(LlamaToken::new).collect::<Vec<_>>();
        // Turn 1: [sys(0..3), user1(3..8), <|im_start|>assistant\n(8..11), <think>\n(11..13)]
        let turn1 = tokens(&[10, 11, 12, 20, 21, 22, 23, 24, 30, 31, 32, 90, 91]);
        let boundaries = prompt_boundaries(turn1.len(), &[3], Some(11));
        assert_eq!(boundaries, vec![11, 3, 3]);

        // After Turn 1 finishes generating `<think>...</think>\n\nHi`, history has `<think>` at 11.
        let history = tokens(&[
            10, 11, 12, 20, 21, 22, 23, 24, 30, 31, 32, 90, 91, 92, 93, 40, 41,
        ]);
        // Turn 2 strips Turn 1's `<think>...</think>`, placing `"Hi"` (40, 41) right at index 11.
        let turn2 = tokens(&[
            10, 11, 12, 20, 21, 22, 23, 24, 30, 31, 32, 40, 41, 50, 51, 30, 31, 32, 90, 91,
        ]);
        let keep = shared_prefix(&history, &turn2);
        assert_eq!(keep, 11);
        assert!(boundaries.contains(&keep));
    }

    #[test]
    fn speculative_rejection_sampling_preserves_target_distribution() {
        let draft_q = vec![
            (LlamaToken(0), 0.70_f32),
            (LlamaToken(1), 0.20_f32),
            (LlamaToken(2), 0.10_f32),
        ];
        let target_p = [0.25_f32, 0.45_f32, 0.10_f32, 0.20_f32];
        let target: Vec<LlamaTokenData> = target_p
            .iter()
            .enumerate()
            .map(|(i, &p)| LlamaTokenData::new(LlamaToken(i as i32), 0.0, p))
            .collect();

        let mut rng = Rng(0x1234_5678_9abc_def0);
        let trials = 40_000;
        let mut counts = [0_usize; 4];
        for _ in 0..trials {
            let mut u = rng.next_f32();
            let mut drafted = draft_q[0].0;
            for &(id, q) in &draft_q {
                u -= q;
                if u < 0.0 {
                    drafted = id;
                    break;
                }
            }
            let (_, out) = reject_or_resample(&target, LlamaToken(1), drafted, &draft_q, &mut rng);
            counts[out.0 as usize] += 1;
        }
        for (i, &expected) in target_p.iter().enumerate() {
            let observed = counts[i] as f32 / trials as f32;
            assert!(
                (observed - expected).abs() < 0.015,
                "token {i}: observed {observed:.4} vs expected {expected:.4}"
            );
        }
    }
}
