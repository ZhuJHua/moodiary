use std::sync::atomic::{AtomicU64, Ordering};
use std::time::{SystemTime, UNIX_EPOCH};

use llama_cpp_2::context::session::LlamaStateSeqFlags;
use llama_cpp_2::llama_batch::LlamaBatchExt;
use llama_cpp_2::sampling::LlamaSampler;
use llama_cpp_2::token::LlamaToken;
use llama_cpp_2::token::data::LlamaTokenData;
use llama_cpp_2::token::data_array::LlamaTokenDataArray;

use crate::api::llama::{GenerationEvent, LlamaErrorKind, PromptPart};
use crate::log;
use crate::session::{Draft, Kind, Output, PROMPT_BATCH, Session};
use crate::text::TextDecoder;
use crate::worker::{Cancel, Result, error};

const MAX_CHECKPOINTS: usize = 4;
const MAX_CHECKPOINT_BYTES: usize = 256 * 1024 * 1024;

const TOP_K: i32 = 20;
const TOP_P: f32 = 0.95;
const MIN_P: f32 = 0.05;
const TEMP: f32 = 0.7;
const PENALTY_LAST_N: i32 = 64;
const PRESENCE_PENALTY: f32 = 0.4;

type TokenProbs = Vec<(LlamaToken, f32)>;

struct Rng(u64);

impl Rng {
    fn next_u64(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        z ^ (z >> 31)
    }

    /// Uniform float in `[0.0, 1.0)`.
    fn next_f32(&mut self) -> f32 {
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

impl Draft<'_> {
    fn propose(
        &mut self,
        anchor: LlamaToken,
        pos: usize,
        count: usize,
        greedy: bool,
        rng: &mut Rng,
    ) -> Result<(Vec<LlamaToken>, Vec<TokenProbs>)> {
        let rejected = |e: &dyn std::fmt::Display| error(LlamaErrorKind::Native, e.to_string());
        let total = 1 + count;
        let mut batch = LlamaBatchExt::new(&mut self.context);
        for i in 0..total {
            let token = if i == 0 { anchor } else { self.mask };
            let index = batch.add_token(0, token).map_err(|e| rejected(&e))?;
            batch
                .set_positions(index, [(pos + i) as i32, 0, 0, 0])
                .map_err(|e| rejected(&e))?;
        }
        let decoded = batch.decode();
        if decoded.is_err() || log::out_of_memory() {
            return Err(log::failure("Decode draft block", LlamaErrorKind::Native));
        }

        let top_k = self.selector_top_k;
        let mut tokens = Vec::with_capacity(count);
        let mut probs = Vec::with_capacity(if greedy { 0 } else { count });
        let mut predecessor = 0;
        for i in 1..total {
            let row = self
                .context
                .embeddings_nextn_ith(i as i32)
                .map_err(|e| rejected(&e))?;
            if i == 1 && log::out_of_memory() {
                return Err(log::failure("Decode draft block", LlamaErrorKind::Native));
            }
            let start = top_k + predecessor * top_k;
            let scores = &row[start..start + top_k];
            if greedy {
                predecessor = argmax(scores);
                tokens.push(LlamaToken(row[predecessor] as i32));
            } else {
                let (picked, step_probs) = sample_lattice_step(&row[..top_k], scores, rng);
                predecessor = picked;
                tokens.push(LlamaToken(row[predecessor] as i32));
                probs.push(step_probs);
            }
        }
        self.context
            .kv_cache_seq_rm(0, Some(pos as u32), None)
            .map_err(|e| rejected(&e))?;
        Ok((tokens, probs))
    }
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

fn sample_lattice_step(raw_ids: &[f32], scores: &[f32], rng: &mut Rng) -> (usize, TokenProbs) {
    let best = argmax(scores);
    let max_score = scores[best];
    let mut dist = Vec::with_capacity(scores.len());
    let mut sum = 0.0_f32;
    for (k, &score) in scores.iter().enumerate() {
        let p = ((score - max_score) / TEMP).exp();
        sum += p;
        dist.push((LlamaToken(raw_ids[k] as i32), p));
    }
    for entry in &mut dist {
        entry.1 /= sum;
    }
    let mut draw = rng.next_f32();
    let mut chosen = best;
    for (k, &(_, p)) in dist.iter().enumerate() {
        draw -= p;
        if draw < 0.0 {
            chosen = k;
            break;
        }
    }
    (chosen, dist)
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
            self.inject_draft(start, end - start)?;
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
            let text = decoder.push(&self.vocab.token_to_piece(token, true, None));
            if !text.is_empty() {
                publish(GenerationEvent::Text { text })?;
            }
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
        if max_tokens == 0 {
            return Ok((0, true));
        }
        cancel.check()?;
        let first = sampler.sample(&self.context, -1);
        self.check_oom()?;
        if self.vocab.is_eog(first) {
            return Ok((0, false));
        }
        let mut generated = 1;
        let text = decoder.push(&self.vocab.token_to_piece(first, true, None));
        if !text.is_empty() {
            publish(GenerationEvent::Text { text })?;
        }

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
            let (draft_tokens, draft_q) = {
                let draft = self.draft.as_mut().expect("checked draft is Some");
                let count = (draft.block_size - 1).min(remaining - 1);
                if count == 0 {
                    (Vec::new(), Vec::new())
                } else {
                    match draft.propose(pending, n_past, count, greedy, &mut draft_rng) {
                        Ok(proposed) => proposed,
                        Err(e) => {
                            self.reset();
                            return Err(e);
                        }
                    }
                }
            };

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
            self.inject_draft(n_past, committed)?;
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
                let text = decoder.push(&self.vocab.token_to_piece(token, true, None));
                if !text.is_empty() {
                    publish(GenerationEvent::Text { text })?;
                }
            }

            if self.vocab.is_eog(next_token) {
                truncated = false;
                break;
            }
            generated += 1;
            let text = decoder.push(&self.vocab.token_to_piece(next_token, true, None));
            if !text.is_empty() {
                publish(GenerationEvent::Text { text })?;
            }
            pending = next_token;
        }
        Ok((generated, truncated))
    }

    fn batch_end(&self, start: usize, total: usize, boundaries: &[usize]) -> usize {
        let end = total.min(start + PROMPT_BATCH);
        if !self.model.is_hybrid() {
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
            let pos_min = draft.context.kv_cache_seq_pos_min(0);
            if (pos_min >= 0 && (keep as i32) < pos_min)
                || draft
                    .context
                    .kv_cache_seq_rm(0, Some(keep as u32), None)
                    .is_err()
            {
                draft.context.clear_kv_cache();
            }
        }
        self.history.truncate(keep);
        true
    }

    /// Removing tokens does not rewind the recurrent state of a hybrid model.
    fn restore_checkpoint(&mut self) {
        let restored = match self.checkpoints.last_key_value() {
            Some((&at, state)) => self.context.state_seq_set(state, 0).is_ok() && self.truncate(at),
            None => false,
        };
        if !restored {
            self.reset();
        }
    }

    fn checkpoint(&mut self, boundaries: &[usize]) {
        let at = self.history.len();
        if !self.model.is_hybrid()
            || !boundaries.contains(&at)
            || self.checkpoints.contains_key(&at)
        {
            return;
        }
        let flags = LlamaStateSeqFlags::PARTIAL_ONLY;
        let size = self.context.state_seq_get_size_ext(0, flags);
        if size == 0 || size > MAX_CHECKPOINT_BYTES {
            return;
        }
        let Ok(state) = self.context.state_seq_get(0, flags) else {
            return;
        };
        if self.checkpoints.len() == MAX_CHECKPOINTS {
            self.checkpoints.pop_first();
        }
        self.checkpoints.insert(at, state);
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

    fn part(text: &str, special: bool) -> PromptPart {
        PromptPart {
            text: text.into(),
            special,
        }
    }

    fn open_cancel() -> Cancel {
        use tokio_util::sync::CancellationToken;
        Cancel::for_test(CancellationToken::new())
    }

    fn collect_generation(
        session: &mut Session<'_>,
        prompt: &[PromptPart],
        max_tokens: usize,
        greedy: bool,
        cancel: &Cancel,
    ) -> (String, u32, Option<usize>) {
        use std::cell::RefCell;

        let out = RefCell::new(String::new());
        let first_progress = RefCell::new(None);
        let event = session
            .generate(prompt, max_tokens, greedy, cancel, &|ev| {
                match ev {
                    GenerationEvent::Text { text } => out.borrow_mut().push_str(&text),
                    GenerationEvent::Progress { processed, .. } => {
                        first_progress
                            .borrow_mut()
                            .get_or_insert(processed as usize);
                    }
                    _ => {}
                }
                true
            })
            .unwrap();
        let GenerationEvent::Finished {
            generated_tokens, ..
        } = event
        else {
            panic!("expected Finished");
        };
        (
            out.into_inner(),
            generated_tokens,
            first_progress.into_inner(),
        )
    }

    #[test]
    fn qwen35_live_turn_two_hits_turn_one_post_user_checkpoint() {
        const MODEL: &str = "/Volumes/zhujinghua/qwen-models/Qwen3.5-4B-Q4_K_M.gguf";
        if !std::path::Path::new(MODEL).is_file() {
            return;
        }
        let cancel = open_cancel();
        let model = crate::session::load(MODEL, &cancel, |_| true).unwrap();
        assert!(model.is_hybrid());
        let mut session = Session::new(&model, None, 2048, &cancel).unwrap();

        let turn1 = vec![
            part("<|im_start|>system\n", true),
            part("Reply briefly.", false),
            part("<|im_end|>\n", true),
            part("<|im_start|>user\n", true),
            part("Say OK.", false),
            part("<|im_end|>\n", true),
            part("<|im_start|>assistant\n", true),
            part("<think>\n", true),
        ];
        let tokenized1 = session.tokenize(&turn1);
        let post_user = tokenized1.assistant_turn.unwrap();
        assert!(post_user < tokenized1.ids.len());
        assert!(post_user > tokenized1.user_turns[0]);

        let (reply1, gen1, _) = collect_generation(&mut session, &turn1, 24, true, &cancel);
        assert!(gen1 > 0);
        assert!(session.checkpoints.contains_key(&post_user));

        // Qwen3.5 drops Turn 1's `<think>...</think>` on Turn 2, diverging right at `post_user`.
        let stripped = reply1
            .split_once("</think>")
            .map_or(reply1.trim(), |(_, body)| body.trim());
        let turn2 = vec![
            part("<|im_start|>system\n", true),
            part("Reply briefly.", false),
            part("<|im_end|>\n", true),
            part("<|im_start|>user\n", true),
            part("Say OK.", false),
            part("<|im_end|>\n", true),
            part("<|im_start|>assistant\n", true),
            part(stripped, false),
            part("<|im_end|>\n", true),
            part("<|im_start|>user\n", true),
            part("Now say YES.", false),
            part("<|im_end|>\n", true),
            part("<|im_start|>assistant\n", true),
            part("<think>\n", true),
        ];
        let tokenized2 = session.tokenize(&turn2);
        assert_eq!(shared_prefix(&session.history, &tokenized2.ids), post_user);
        session.rewind(&tokenized2.ids);
        assert_eq!(
            session.history.len(),
            post_user,
            "Turn 2 must restore Turn 1's post-user checkpoint rather than evicting it"
        );

        let (_, gen2, first_progress) =
            collect_generation(&mut session, &turn2, 16, false, &cancel);
        assert!(gen2 > 0);
        assert!(first_progress.unwrap() > post_user);
    }

    #[test]
    #[ignore = "benchmarks 15GB Qwen3.8-27B + DFlash2 on local Metal GPU"]
    fn qwen38_dflash2_speculative_verification_and_benchmark() {
        use std::time::Instant;

        const TARGET: &str = "/Volumes/zhujinghua/qwen-models/Qwen3.8-27B-UD-Q4_K_M.gguf";
        const DRAFT: &str = "/Volumes/zhujinghua/qwen-models/Qwen3.8-27B-DFlash2-Q4_K_M.gguf";
        assert!(std::path::Path::new(TARGET).is_file(), "missing {TARGET}");
        assert!(std::path::Path::new(DRAFT).is_file(), "missing {DRAFT}");

        let cancel = open_cancel();
        let target = crate::session::load(TARGET, &cancel, |_| true).unwrap();
        let draft = crate::session::load(DRAFT, &cancel, |_| true).unwrap();

        let make_prompt = || {
            vec![
                part("<|im_start|>system\n", true),
                part("You are a helpful coding and writing assistant.", false),
                part("<|im_end|>\n", true),
                part("<|im_start|>user\n", true),
                part(
                    "Write a clear Rust function `binary_search(xs: &[i32], target: i32) -> Option<usize>` and briefly explain its loop invariant.",
                    false,
                ),
                part("<|im_end|>\n", true),
                part("<|im_start|>assistant\n", true),
                part("<think>\n\n</think>\n\n", true),
            ]
        };
        let prompt = make_prompt();

        // 1. Baseline target-only (greedy=true and greedy=false)
        let mut base_session = Session::new(&target, None, 4096, &cancel).unwrap();
        let t0 = Instant::now();
        let (base_greedy_text, base_greedy_n, _) =
            collect_generation(&mut base_session, &prompt, 128, true, &cancel);
        let base_greedy_secs = t0.elapsed().as_secs_f64();

        base_session.reset();
        let t1 = Instant::now();
        let (_, base_sampled_n, _) =
            collect_generation(&mut base_session, &prompt, 128, false, &cancel);
        let base_sampled_secs = t1.elapsed().as_secs_f64();
        drop(base_session);

        // 2. DFlash2 speculative decoding (greedy=true, multi-turn + rewind, greedy=false)
        let mut spec_session = Session::new(&target, Some(&draft), 4096, &cancel).unwrap();
        let t2 = Instant::now();
        let (spec_greedy_text, spec_greedy_n, _) =
            collect_generation(&mut spec_session, &prompt, 128, true, &cancel);
        let spec_greedy_secs = t2.elapsed().as_secs_f64();
        assert!(spec_greedy_text.contains("binary_search"));
        assert_eq!(base_greedy_text, spec_greedy_text);
        assert!(
            !spec_session.checkpoints.is_empty(),
            "Qwen3.8-27B must retain recurrent checkpoints"
        );

        // Multi-turn continuation (Turn 2 appends user follow-up after Turn 1)
        let mut turn2 = make_prompt();
        turn2.push(part(spec_greedy_text.trim(), false));
        turn2.push(part("<|im_end|>\n", true));
        turn2.push(part("<|im_start|>user\n", true));
        turn2.push(part(
            "Now write a 2-line unit test for empty and single-element slices.",
            false,
        ));
        turn2.push(part("<|im_end|>\n", true));
        turn2.push(part("<|im_start|>assistant\n", true));
        turn2.push(part("<think>\n\n</think>\n\n", true));

        let (turn2_text, turn2_n, _) =
            collect_generation(&mut spec_session, &turn2, 96, false, &cancel);
        assert!(turn2_n > 0 && !turn2_text.trim().is_empty());

        // Multi-turn rewind back to an edited Turn 1 user prompt (restores system checkpoint across target + draft!)
        let edited_turn1 = vec![
            part("<|im_start|>system\n", true),
            part("You are a helpful coding and writing assistant.", false),
            part("<|im_end|>\n", true),
            part("<|im_start|>user\n", true),
            part(
                "Give three bullet points on why Rust slices prevent out-of-bounds bugs.",
                false,
            ),
            part("<|im_end|>\n", true),
            part("<|im_start|>assistant\n", true),
            part("<think>\n\n</think>\n\n", true),
        ];
        let (edited_text, edited_n, edited_first_progress) =
            collect_generation(&mut spec_session, &edited_turn1, 96, false, &cancel);
        assert!(edited_n > 0 && !edited_text.trim().is_empty());
        assert!(!spec_session.checkpoints.is_empty());
        let sys_boundary = spec_session.tokenize(&edited_turn1).user_turns[0];
        assert!(
            edited_first_progress.unwrap() > sys_boundary,
            "Rewind must restore system checkpoint instead of recomputing from 0"
        );

        // Long (>2560 tok) prompt exercises n_batch=1024 / ubatch=512 draft injection
        // and draft SWA window eviction; rewinding past pos_min clears only draft KV.
        let long_user =
            "Rust ownership and borrowing enforce memory safety at compile time. ".repeat(280);
        let long_prompt = vec![
            part("<|im_start|>system\n", true),
            part("You are a helpful coding and writing assistant.", false),
            part("<|im_end|>\n", true),
            part("<|im_start|>user\n", true),
            part(&long_user, false),
            part("<|im_end|>\n", true),
            part("<|im_start|>assistant\n", true),
            part("<think>\n\n</think>\n\n", true),
        ];
        let (long_text, long_n, _) =
            collect_generation(&mut spec_session, &long_prompt, 32, false, &cancel);
        assert!(long_n > 0 && !long_text.trim().is_empty());
        let draft_pos_min = spec_session
            .draft
            .as_ref()
            .unwrap()
            .context
            .kv_cache_seq_pos_min(0);
        assert!(
            draft_pos_min > sys_boundary as i32,
            "draft SWA window should evict past sys_boundary ({draft_pos_min} <= {sys_boundary})"
        );
        let (rewound_text, rewound_n, rewound_first) =
            collect_generation(&mut spec_session, &edited_turn1, 32, false, &cancel);
        assert!(rewound_n > 0 && !rewound_text.trim().is_empty());
        assert!(
            rewound_first.unwrap() > sys_boundary,
            "SWA draft eviction must clear only draft KV, preserving target checkpoint"
        );

        // Fresh DFlash2 greedy=false throughput benchmark on the identical 128-token prompt
        spec_session.reset();
        let t3 = Instant::now();
        let (spec_sampled_text, spec_sampled_n, _) =
            collect_generation(&mut spec_session, &prompt, 128, false, &cancel);
        let spec_sampled_secs = t3.elapsed().as_secs_f64();
        assert!(spec_sampled_text.contains("binary_search"));

        let base_g_tps = f64::from(base_greedy_n) / base_greedy_secs;
        let spec_g_tps = f64::from(spec_greedy_n) / spec_greedy_secs;
        let base_s_tps = f64::from(base_sampled_n) / base_sampled_secs;
        let spec_s_tps = f64::from(spec_sampled_n) / spec_sampled_secs;
        println!(
            "BENCHMARK Qwen3.8-27B (128 tok):\n  greedy=true : baseline {base_greedy_n} tok in {base_greedy_secs:.2}s ({base_g_tps:.2} tok/s) vs DFlash2 {spec_greedy_n} tok in {spec_greedy_secs:.2}s ({spec_g_tps:.2} tok/s, {:.2}x)\n  greedy=false: baseline {base_sampled_n} tok in {base_sampled_secs:.2}s ({base_s_tps:.2} tok/s) vs DFlash2 {spec_sampled_n} tok in {spec_sampled_secs:.2}s ({spec_s_tps:.2} tok/s, {:.2}x)\n  greedy exact match: {}",
            spec_g_tps / base_g_tps,
            spec_s_tps / base_s_tps,
            base_greedy_text == spec_greedy_text,
        );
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
