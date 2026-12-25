use llama_cpp_2::token::LlamaToken;

use crate::api::llama::LlamaErrorKind;
use crate::log;
use crate::session::{Kind, Output, POOLED_SEQUENCES, Session};
use crate::worker::{Cancel, Result, error};

impl Session<'_> {
    pub fn embed(&mut self, texts: &[String], cancel: &Cancel) -> Result<Vec<Vec<f32>>> {
        self.expect(Kind::Embedding)?;
        let end = self.vocab.eos();
        let rows = texts
            .iter()
            .map(|text| {
                let mut row = self.encode(text, false);
                row.push(end);
                row
            })
            .collect();
        self.pool(rows, cancel, normalize)
    }

    pub fn rerank(
        &mut self,
        query: &str,
        documents: &[String],
        budget: usize,
        cancel: &Cancel,
    ) -> Result<Vec<f32>> {
        self.expect(Kind::Reranking)?;
        let template = self
            .model
            .meta_val_str("tokenizer.chat_template.rerank")
            .unwrap_or_default();
        let Some((head, middle, tail)) = split_template(&template) else {
            return Err(error(
                LlamaErrorKind::UnsupportedModel,
                "Unknown rerank template",
            ));
        };
        // A leading space or trailing newline belongs to the same token span as the data.
        let mut prefix = self.encode(head, true);
        prefix.extend(self.encode(&format!(" {query}{middle}"), false));
        let tail = self.encode(tail, true);
        let Some(room) = budget.checked_sub(prefix.len() + tail.len()) else {
            return Err(error(
                LlamaErrorKind::ContextOverflow,
                format!("The query leaves no room in {budget} tokens"),
            ));
        };
        let rows = documents
            .iter()
            .map(|document| {
                let mut document = self.encode(&format!(" {document}"), false);
                document.truncate(room);
                [&prefix, &document, &tail]
                    .into_iter()
                    .flatten()
                    .copied()
                    .collect()
            })
            .collect();
        self.pool(rows, cancel, |output| Ok(output[0]))
    }

    fn pool<T>(
        &mut self,
        rows: Vec<Vec<LlamaToken>>,
        cancel: &Cancel,
        read: impl Fn(&[f32]) -> Result<T>,
    ) -> Result<Vec<T>> {
        for row in &rows {
            self.fits(row.len())?;
        }
        let mut results = Vec::with_capacity(rows.len());
        while results.len() < rows.len() {
            cancel.check()?;
            let mut used = 0;
            let group: Vec<&[LlamaToken]> = rows[results.len()..]
                .iter()
                .take(POOLED_SEQUENCES)
                .take_while(|row| {
                    used += row.len();
                    used <= self.context_length
                })
                .map(Vec::as_slice)
                .collect();
            // Unlike clear_kv_cache, this does not zero the whole buffer.
            let cleared = self.context.clear_kv_cache_seq(None, None, None);
            if cleared != Ok(true) {
                self.reset();
            }
            self.decode(&group, 0, Output::Embeddings)?;
            for sequence in 0..group.len() {
                let output = self
                    .context
                    .embeddings_seq_ith(sequence as i32)
                    .map_err(|e| error(LlamaErrorKind::Native, e.to_string()))?;
                if sequence == 0 && log::out_of_memory() {
                    self.reset();
                    return Err(log::failure("Decode", LlamaErrorKind::Native));
                }
                results.push(read(output)?);
            }
        }
        Ok(results)
    }
}

/// Splits `…<Query>: {query}…<Document>: {document}…`, leaving out the spaces before the fields.
fn split_template(template: &str) -> Option<(&str, &str, &str)> {
    let (head, rest) = template.split_once(" {query}")?;
    let (middle, tail) = rest.split_once(" {document}")?;
    (head.ends_with("<Query>:") && middle.ends_with("<Document>:")).then_some((head, middle, tail))
}

fn normalize(vector: &[f32]) -> Result<Vec<f32>> {
    let norm = vector
        .iter()
        .map(|&x| f64::from(x) * f64::from(x))
        .sum::<f64>()
        .sqrt();
    if norm == 0.0 || !norm.is_finite() {
        return Err(error(LlamaErrorKind::Native, "Invalid embedding"));
    }
    Ok(vector
        .iter()
        .map(|&x| (f64::from(x) / norm) as f32)
        .collect())
}
