use std::collections::HashMap;
use std::sync::Arc;

use anyhow::{Context, Result, anyhow};
use krilla::Data;
use krilla::text::{Font as KrillaFont, Tag};
use parley::FontContext;
use parley::fontique::{Blob, Collection, CollectionOptions};

use crate::ir::IrDoc;

mod layout;
mod render;

pub struct PdfStyle {
    pub font_path: String,
    pub font_size_pt: f64,
    pub line_spacing: f64,
    pub first_line_indent: bool,
    pub page_width_mm: f64,
    pub page_height_mm: f64,
    pub page_margin_mm: f64,
    pub include_meta: bool,
    pub video_label: String,
    pub audio_label: String,
    pub attachment_label: String,
}

pub(crate) type VarCoords = Vec<([u8; 4], u32)>;

pub(crate) struct FontPack {
    data: Data,
    pub(crate) family_name: String,
    pub(crate) font_cx: FontContext,
    krilla_fonts: HashMap<(u32, VarCoords), KrillaFont>,
}

impl FontPack {
    pub(crate) fn from_path(path: &str) -> Result<Self> {
        let bytes = std::fs::read(path).with_context(|| format!("读取字体失败：{path}"))?;
        Self::from_bytes(bytes)
    }

    pub(crate) fn from_bytes(bytes: Vec<u8>) -> Result<Self> {
        let blob: Arc<dyn AsRef<[u8]> + Send + Sync> = Arc::new(bytes);
        let data = Data::from(Arc::clone(&blob));
        let default_font =
            KrillaFont::new(data.clone(), 0).ok_or_else(|| anyhow!("字体文件里没有可用的字体"))?;

        let mut font_cx = FontContext {
            collection: Collection::new(CollectionOptions {
                shared: false,
                system_fonts: false,
            }),
            source_cache: Default::default(),
        };
        let registered = font_cx
            .collection
            .register_fonts(Blob::new(Arc::clone(&blob)), None);
        let family_id = registered
            .first()
            .map(|(id, _)| *id)
            .ok_or_else(|| anyhow!("字体文件里没有可用的字体"))?;
        let family_name = font_cx
            .collection
            .family_name(family_id)
            .ok_or_else(|| anyhow!("字体文件里没有可用的字体"))?
            .to_string();

        let mut krilla_fonts = HashMap::new();
        krilla_fonts.insert((0, Vec::new()), default_font);

        Ok(Self {
            data,
            family_name,
            font_cx,
            krilla_fonts,
        })
    }

    pub(crate) fn krilla_font(
        &mut self,
        face_index: u32,
        variations: &[([u8; 4], u32)],
    ) -> Result<KrillaFont> {
        let key = (face_index, variations.to_vec());
        if let Some(font) = self.krilla_fonts.get(&key) {
            return Ok(font.clone());
        }
        let font = if variations.is_empty() {
            KrillaFont::new(self.data.clone(), face_index)
        } else {
            let coords: Vec<(Tag, f32)> = variations
                .iter()
                .map(|(tag, bits)| (Tag::new(tag), f32::from_bits(*bits)))
                .collect();
            KrillaFont::new_variable(self.data.clone(), face_index, &coords)
        }
        .ok_or_else(|| anyhow!("无法加载字体实例（face={face_index}）"))?;

        self.krilla_fonts.insert(key, font.clone());
        Ok(font)
    }
}

pub fn write_pdf(
    docs: Vec<IrDoc>,
    style: &PdfStyle,
    out_path: String,
    cancelled: &dyn Fn() -> bool,
) -> Result<()> {
    let mut fonts = FontPack::from_path(&style.font_path)?;
    let plan = layout::layout_document(&docs, style, &mut fonts, cancelled)?;
    let bytes = render::render_pdf(plan, &mut fonts, cancelled)?;
    if cancelled() {
        anyhow::bail!("cancelled");
    }
    std::fs::write(&out_path, bytes).with_context(|| format!("写入失败：{out_path}"))?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fixture;
    use crate::ir::{IrBlock, IrCell, IrCodeToken, IrDividerVariant, IrRow, IrSpan};
    use crate::pdf::layout::{DrawOp, LinkTarget, RenderedPlan};
    use std::collections::BTreeSet;
    use std::io::Read;
    use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};

    pub(super) fn font_path() -> String {
        let dir = std::path::Path::new(env!("CARGO_MANIFEST_DIR"));
        dir.join("../../mui/assets/fonts/Dosis.ttf")
            .canonicalize()
            .expect("测试字体不见了")
            .to_string_lossy()
            .into_owned()
    }

    pub(super) fn style() -> PdfStyle {
        PdfStyle {
            font_path: font_path(),
            font_size_pt: 11.0,
            line_spacing: 1.5,
            first_line_indent: true,
            page_width_mm: 210.0,
            page_height_mm: 297.0,
            page_margin_mm: 20.0,
            include_meta: true,
            video_label: "Video".into(),
            audio_label: "Audio".into(),
            attachment_label: "File".into(),
        }
    }

    fn temp_dir(name: &str) -> std::path::PathBuf {
        static COUNTER: AtomicUsize = AtomicUsize::new(0);
        let n = COUNTER.fetch_add(1, Ordering::Relaxed);
        let dir =
            std::env::temp_dir().join(format!("moodiary-pdf-{}-{name}-{n}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    fn temp(name: &str) -> String {
        temp_dir(name)
            .join(format!("{name}.pdf"))
            .to_string_lossy()
            .into_owned()
    }

    fn read_head(path: &str, n: usize) -> Vec<u8> {
        let mut f = std::fs::File::open(path).expect("产物不存在");
        let mut buf = vec![0u8; n];
        let read = f.read(&mut buf).unwrap();
        buf.truncate(read);
        buf
    }

    fn plan_for(docs: &[IrDoc], st: &PdfStyle) -> (RenderedPlan, Vec<u8>) {
        let mut fonts = FontPack::from_path(&st.font_path).unwrap();
        let plan = layout::layout_document(docs, st, &mut fonts, &|| false).unwrap();
        let pdf = render::render_pdf(plan.clone(), &mut fonts, &|| false).unwrap();
        assert_eq!(&pdf[..5], b"%PDF-");
        (plan, pdf)
    }

    fn rendered_blocks(blocks: Vec<IrBlock>) -> RenderedPlan {
        let st = style();
        let (plan, _) = plan_for(&[fixture::doc(blocks)], &st);
        plan
    }

    fn all_text(plan: &RenderedPlan) -> String {
        let mut out = String::new();
        for page in &plan.pages {
            for op in &page.ops {
                if let DrawOp::TextRun { text, .. } = op {
                    out.push_str(text);
                }
            }
        }
        out
    }

    fn line_ops(plan: &RenderedPlan) -> Vec<(f32, bool)> {
        let mut out = Vec::new();
        for page in &plan.pages {
            for op in &page.ops {
                if let DrawOp::Line { x1, x2, dash, .. } = op {
                    out.push(((x2 - x1).abs(), dash.is_some()));
                }
            }
        }
        out
    }

    fn word_width(word: &str) -> f32 {
        let plan = rendered_blocks(vec![fixture::para(vec![IrSpan {
            text: word.into(),
            underline: true,
            ..Default::default()
        }])]);
        line_ops(&plan)[0].0
    }

    #[test]
    fn writes_valid_pdf() {
        let out = temp("basic");
        let styled = |text: &str, f: fn(&mut IrSpan)| {
            let mut s = fixture::sp(text);
            f(&mut s);
            s
        };
        let docs = vec![IrDoc {
            id: "a".into(),
            time: "2026-08-04 09:30".into(),
            weather: vec!["Cloudy".into()],
            position: vec!["Hangzhou".into()],
            tags: vec![],
            category_name: Some("Daily".into()),
            blocks: vec![
                IrBlock::Heading {
                    level: 1,
                    spans: vec![fixture::sp("Morning")],
                },
                fixture::para(vec![
                    fixture::sp("plain "),
                    styled("bold", |s| s.bold = true),
                    fixture::sp(" "),
                    styled("italic", |s| s.italic = true),
                    fixture::sp(" "),
                    styled("struck", |s| s.strike = true),
                    fixture::sp(" "),
                    styled("under", |s| s.underline = true),
                    fixture::sp(" "),
                    styled("code", |s| s.code = true),
                    fixture::sp(" "),
                    IrSpan {
                        text: "link".into(),
                        href: Some("https://example.com".into()),
                        ..Default::default()
                    },
                ]),
                IrBlock::Divider {
                    variant: IrDividerVariant::Solid,
                    label: None,
                },
                IrBlock::Quote {
                    children: vec![fixture::text_para("quoted")],
                },
                IrBlock::Code {
                    language: Some("dart".into()),
                    text: "print(\"hi\");".into(),
                    tokens: vec![],
                },
                IrBlock::List {
                    ordered: false,
                    start: 1,
                    items: vec![
                        fixture::item(vec![fixture::text_para("done")], Some(true)),
                        fixture::item(vec![fixture::text_para("todo")], Some(false)),
                    ],
                },
                IrBlock::List {
                    ordered: true,
                    start: 3,
                    items: vec![
                        fixture::item(vec![fixture::text_para("third")], None),
                        fixture::item(vec![fixture::text_para("fourth")], None),
                    ],
                },
                IrBlock::Table {
                    rows: vec![
                        IrRow {
                            cells: vec![IrCell {
                                header: true,
                                colspan: 2,
                                ..fixture::cell(vec![fixture::text_para("merged head")])
                            }],
                        },
                        IrRow {
                            cells: vec![
                                fixture::cell(vec![fixture::text_para("a")]),
                                fixture::cell(vec![fixture::text_para("b")]),
                            ],
                        },
                    ],
                },
            ],
        }];

        write_pdf(docs, &style(), out.clone(), &|| false).expect("导出应当成功");
        assert_eq!(&read_head(&out, 5), b"%PDF-");
        assert!(std::fs::metadata(&out).unwrap().len() > 1000);
    }

    #[test]
    fn special_characters_render_verbatim() {
        let out = temp("special");
        let payloads = [
            r#"#import "@preview/x": *"#,
            r#"") ; #import "evil" ; text(""#,
            r#"#let x = 1; #x"#,
            r#"\\\\"#,
            r#"$sum_(i=1)^n i$"#,
            "a@b.com 与 @张三",
            "a<b>c 和 5 * 3 和 _下划线_",
            "C:\\Users\\x // 注释?",
        ];
        for (i, payload) in payloads.iter().enumerate() {
            let docs = vec![IrDoc {
                id: format!("p{i}"),
                ..fixture::doc(vec![fixture::text_para(payload)])
            }];
            write_pdf(docs, &style(), out.clone(), &|| false)
                .unwrap_or_else(|e| panic!("payload {i} 让导出失败了：{e}"));
            assert_eq!(&read_head(&out, 5), b"%PDF-", "payload {i}");
        }
    }

    #[test]
    fn huge_paragraph_completes() {
        let out = temp("huge");
        let unit = "这是一段用于测试的中文正文内容";
        let mut text = String::with_capacity(325253 * 3);
        while text.chars().count() < 325253 {
            text.push_str(unit);
        }
        let docs = vec![IrDoc {
            id: "huge".into(),
            ..fixture::doc(vec![fixture::text_para(&text)])
        }];

        let started = std::time::Instant::now();
        write_pdf(docs, &style(), out.clone(), &|| false).expect("32 万字应当能导出");
        let elapsed = started.elapsed();

        assert_eq!(&read_head(&out, 5), b"%PDF-");
        assert!(elapsed.as_secs() < 60, "耗时 {elapsed:?}，超出预期");
    }

    #[test]
    fn missing_font_fails_loudly() {
        let out = temp("nofont");
        let mut bad = style();
        bad.font_path = "/nowhere/none.ttf".into();
        let docs = vec![fixture::doc(vec![])];
        let err = write_pdf(docs, &bad, out.clone(), &|| false).unwrap_err();
        assert!(err.to_string().contains("读取字体失败"));
        assert!(!std::path::Path::new(&out).exists(), "失败时不应留下文件");
    }

    #[test]
    fn divider_variants_draw_their_shape() {
        let divider = |variant, label: Option<&str>| IrBlock::Divider {
            variant,
            label: label.map(Into::into),
        };

        let solid = rendered_blocks(vec![divider(IrDividerVariant::Solid, None)]);
        assert_eq!(line_ops(&solid).len(), 1, "实线应当画一条");

        let double = rendered_blocks(vec![divider(IrDividerVariant::Double, None)]);
        assert_eq!(line_ops(&double).len(), 2, "双线应当画两条");

        for variant in [IrDividerVariant::Dashed, IrDividerVariant::Dotted] {
            let plan = rendered_blocks(vec![divider(variant, None)]);
            assert!(
                line_ops(&plan).iter().any(|&(_, dashed)| dashed),
                "{variant:?} 应当带 dash"
            );
        }

        let wavy = rendered_blocks(vec![divider(IrDividerVariant::Wavy, None)]);
        assert!(
            wavy.pages
                .iter()
                .flat_map(|p| &p.ops)
                .any(|op| matches!(op, DrawOp::WavyLine { .. })),
            "波浪线应当是一条曲线"
        );

        let labelled = rendered_blocks(vec![divider(IrDividerVariant::Text, Some("Day two"))]);
        let text = all_text(&labelled);
        assert!(
            text.contains("Day two"),
            "文字分隔线应当画出标签，实际：{text:?}"
        );
        assert_eq!(line_ops(&labelled).len(), 2, "标签两侧各一条线");

        let blank = rendered_blocks(vec![divider(IrDividerVariant::Text, Some("  "))]);
        assert_eq!(line_ops(&blank).len(), 1, "空标签退化成实线");
    }

    #[test]
    fn media_and_attachment_labels() {
        let media = |kind: &str, name: Option<&str>, filename: &str| IrBlock::Media {
            kind: kind.into(),
            name: name.map(Into::into),
            filename: filename.into(),
            path: format!("/nowhere/{filename}"),
            cover_path: None,
            width_percent: None,
        };
        let plan = rendered_blocks(vec![
            IrBlock::Attachment {
                name: "report.pdf".into(),
                filename: "file-0190aa11.pdf".into(),
                path: "/nowhere/file-0190aa11.pdf".into(),
                mime: Some("application/pdf".into()),
                size: Some(2048),
            },
            IrBlock::Attachment {
                name: "notes.txt".into(),
                filename: "file-0190aa12.txt".into(),
                path: "/nowhere/file-0190aa12.txt".into(),
                mime: None,
                size: None,
            },
            media("audio", Some("Morning walk"), "audio-0190aa11.m4a"),
            media("video", None, "video-0190aa12.mp4"),
        ]);
        let text = all_text(&plan);
        assert!(
            text.contains("[File] report.pdf · 2.0 KB"),
            "实际：{text:?}"
        );
        assert!(text.contains("[File] notes.txt"), "实际：{text:?}");
        assert!(text.contains("[Audio] Morning walk"), "实际：{text:?}");
        assert!(!text.contains("audio-0190aa11"), "有名字时不露文件名");
        assert!(
            text.contains("[Video] video-0190aa12.mp4"),
            "实际：{text:?}"
        );
    }

    #[test]
    fn missing_image_is_skipped_and_valid_images_embed() {
        let dir = temp_dir("images");
        let jpg = dir.join("photo.jpg");
        let png = dir.join("pic.png");
        std::fs::write(&jpg, fixture::TINY_JPEG).unwrap();
        std::fs::write(&png, fixture::TINY_PNG).unwrap();

        let plan = rendered_blocks(vec![
            fixture::image("/nowhere/gone.jpg"),
            IrBlock::Image {
                path: jpg.to_string_lossy().into_owned(),
                alt: None,
                width_percent: Some(50),
                is_external: false,
            },
            IrBlock::Image {
                path: png.to_string_lossy().into_owned(),
                alt: None,
                width_percent: Some(80),
                is_external: false,
            },
            IrBlock::Image {
                path: "https://example.com/pic.png".into(),
                alt: None,
                width_percent: None,
                is_external: true,
            },
            fixture::text_para("after"),
        ]);

        let img_count = plan
            .pages
            .iter()
            .flat_map(|p| &p.ops)
            .filter(|op| matches!(op, DrawOp::Image { .. }))
            .count();
        assert_eq!(img_count, 2, "本地 JPEG 和 PNG 应当都被嵌入，缺图跳过");
        assert!(
            plan.pages.iter().flat_map(|p| &p.links).any(
                |l| matches!(&l.target, LinkTarget::Uri(u) if u == "https://example.com/pic.png")
            ),
            "外链图应当变成可点击链接"
        );
    }

    #[test]
    fn code_block_renders_prehighlighted_colors() {
        let plan = rendered_blocks(vec![IrBlock::Code {
            language: Some("dart".into()),
            text: "// comment\nvoid main() { print(\"x\"); }".into(),
            tokens: vec![
                IrCodeToken {
                    text: "// comment\n".into(),
                    color: Some(0x6A737D),
                    bold: false,
                    italic: true,
                },
                IrCodeToken {
                    text: "void".into(),
                    color: Some(0xD73A49),
                    bold: true,
                    italic: false,
                },
                IrCodeToken {
                    text: " main() { print(".into(),
                    color: None,
                    bold: false,
                    italic: false,
                },
                IrCodeToken {
                    text: "\"x\"".into(),
                    color: Some(0x032F62),
                    bold: false,
                    italic: false,
                },
                IrCodeToken {
                    text: "); }".into(),
                    color: None,
                    bold: false,
                    italic: false,
                },
            ],
        }]);

        let mut hexes = BTreeSet::new();
        for page in &plan.pages {
            for op in &page.ops {
                if let DrawOp::TextRun {
                    color: [r, g, b], ..
                } = op
                {
                    hexes.insert(format!("{r:02X}{g:02X}{b:02X}"));
                }
            }
        }

        for (scope, hex) in [
            ("关键字", "D73A49"),
            ("注释", "6A737D"),
            ("字符串", "032F62"),
        ] {
            assert!(
                hexes.contains(hex),
                "{scope}应当染成 #{hex}，实际出现的颜色：{hexes:?}"
            );
        }
    }

    #[test]
    fn inline_marks_do_not_bleed_into_adjacent_spaces() {
        let plan = rendered_blocks(vec![
            fixture::para(vec![
                IrSpan {
                    text: "AAA".into(),
                    strike: true,
                    ..Default::default()
                },
                fixture::sp(" "),
                IrSpan {
                    text: "BBB".into(),
                    underline: true,
                    ..Default::default()
                },
                fixture::sp(" "),
                IrSpan {
                    text: "CCC".into(),
                    highlight: true,
                    ..Default::default()
                },
                fixture::sp(" "),
                IrSpan {
                    text: "DDD".into(),
                    href: Some("https://example.com".into()),
                    ..Default::default()
                },
            ]),
            fixture::para(vec![
                IrSpan {
                    text: "EEE".into(),
                    bold: true,
                    ..Default::default()
                },
                fixture::sp(" "),
                IrSpan {
                    text: "FFF".into(),
                    italic: true,
                    ..Default::default()
                },
            ]),
        ]);

        let text = all_text(&plan);
        assert!(text.contains("AAA BBB CCC DDD"), "实际渲染：{text:?}");
        assert!(text.contains("EEE FFF"), "实际渲染：{text:?}");

        let lines = line_ops(&plan);
        assert_eq!(lines.len(), 2, "只该有删除线和下划线两条线");
        assert!((lines[0].0 - word_width("AAA")).abs() < 0.05);
        assert!((lines[1].0 - word_width("BBB")).abs() < 0.05);

        let highlights: Vec<_> = plan
            .pages
            .iter()
            .flat_map(|p| &p.ops)
            .filter_map(|op| match op {
                DrawOp::Rect {
                    w,
                    fill: Some([255, 240, 160]),
                    ..
                } => Some(*w),
                _ => None,
            })
            .collect();
        assert_eq!(highlights.len(), 1, "应当只有一块高亮底色");
        assert!((highlights[0] - word_width("CCC")).abs() < 0.05);

        assert!(
            plan.pages[0]
                .links
                .iter()
                .any(|l| matches!(&l.target, LinkTarget::Uri(u) if u == "https://example.com")),
            "外链应当产生 PDF LinkAnnotation"
        );
    }

    #[test]
    fn table_supports_colspan_rowspan_and_multipage_split() {
        let mut rows = vec![
            IrRow {
                cells: vec![IrCell {
                    header: true,
                    colspan: 3,
                    ..fixture::cell(vec![fixture::text_para("Title Banner")])
                }],
            },
            IrRow {
                cells: vec![
                    IrCell {
                        rowspan: 2,
                        ..fixture::cell(vec![fixture::text_para("Span2")])
                    },
                    IrCell {
                        align: Some("center".into()),
                        ..fixture::cell(vec![fixture::text_para("R1C2")])
                    },
                    IrCell {
                        align: Some("right".into()),
                        ..fixture::cell(vec![fixture::text_para("R1C3")])
                    },
                ],
            },
            IrRow {
                cells: vec![
                    fixture::cell(vec![fixture::text_para("R2C2")]),
                    fixture::cell(vec![fixture::text_para("R2C3")]),
                ],
            },
        ];
        for i in 0..45 {
            rows.push(IrRow {
                cells: vec![
                    fixture::cell(vec![fixture::text_para(&format!("row-{i}-a"))]),
                    fixture::cell(vec![fixture::text_para(&format!("row-{i}-b"))]),
                    fixture::cell(vec![fixture::text_para(&format!("row-{i}-c"))]),
                ],
            });
        }

        let plan = rendered_blocks(vec![IrBlock::Table { rows }]);
        assert!(
            plan.pages.len() >= 2,
            "长表格应当跨页拆分，实际 {} 页",
            plan.pages.len()
        );
        let text = all_text(&plan);
        assert!(text.contains("Title Banner"));
        assert!(text.contains("Span2"));
        assert!(text.contains("row-44-c"));
        assert!(text.contains(&format!("1 / {}", plan.pages.len())));
    }

    #[test]
    fn diary_links_and_page_breaks_between_docs() {
        let docs = vec![
            IrDoc {
                id: "doc-1".into(),
                blocks: vec![fixture::para(vec![
                    IrSpan {
                        text: "Jump".into(),
                        diary_link_id: Some("doc-2".into()),
                        ..Default::default()
                    },
                    fixture::sp(" "),
                    IrSpan {
                        text: "External".into(),
                        diary_link_id: Some("missing-id".into()),
                        ..Default::default()
                    },
                ])],
                ..fixture::doc(vec![])
            },
            IrDoc {
                id: "doc-2".into(),
                blocks: vec![fixture::text_para("Second diary")],
                ..fixture::doc(vec![])
            },
        ];

        let st = style();
        let (plan, _) = plan_for(&docs, &st);
        assert_eq!(plan.pages.len(), 2, "两篇日记应当分页");
        assert_eq!(plan.doc_start_pages.get("doc-2"), Some(&1));
        assert!(
            plan.pages[0]
                .links
                .iter()
                .any(|l| matches!(&l.target, LinkTarget::DocId(id) if id == "doc-2"))
        );
        let blue_runs: Vec<_> = plan.pages[0]
            .ops
            .iter()
            .filter_map(|op| match op {
                DrawOp::TextRun {
                    text,
                    color: [0x2B, 0x5C, 0xB8],
                    ..
                } => Some(text.as_str()),
                _ => None,
            })
            .collect();
        assert!(blue_runs.contains(&"Jump"));
        assert!(blue_runs.contains(&"External"));
    }

    #[test]
    fn cancellation_aborts_cleanly() {
        let out = temp("cancel");
        let flag = AtomicBool::new(true);
        let docs = vec![fixture::doc(vec![fixture::text_para("hello")])];
        let err = write_pdf(docs, &style(), out.clone(), &|| {
            flag.load(Ordering::Relaxed)
        })
        .unwrap_err();
        assert!(err.to_string().contains("cancelled"));
        assert!(!std::path::Path::new(&out).exists(), "取消时不应留下文件");
    }

    #[test]
    fn first_line_indent_applies_to_body_only() {
        let plan = rendered_blocks(vec![
            fixture::text_para("Body"),
            IrBlock::Quote {
                children: vec![fixture::text_para("Quoted")],
            },
        ]);
        let st = style();
        let margin_pt = (st.page_margin_mm as f32) * (72.0 / 25.4);
        let body_x = plan.pages[0]
            .ops
            .iter()
            .find_map(|op| match op {
                DrawOp::TextRun { x, text, .. } if text == "Body" => Some(*x),
                _ => None,
            })
            .unwrap();
        let quote_x = plan.pages[0]
            .ops
            .iter()
            .find_map(|op| match op {
                DrawOp::TextRun { x, text, .. } if text == "Quoted" => Some(*x),
                _ => None,
            })
            .unwrap();
        let em = st.font_size_pt as f32;
        assert!(
            (body_x - (margin_pt + 2.0 * em)).abs() < 0.5,
            "正文应当首行缩进 2em：body_x={body_x}, expected={}",
            margin_pt + 2.0 * em
        );
        assert!(
            (quote_x - (margin_pt + 1.1 * em)).abs() < 0.5,
            "引用内不应首行缩进：quote_x={quote_x}"
        );
    }

    #[test]
    fn cjk_text_wraps_across_lines_with_punctuation() {
        let mut st = style();
        st.page_width_mm = 70.0;
        st.page_margin_mm = 10.0;
        st.first_line_indent = false;
        st.include_meta = false;

        let text = "今天天气很好，我们在西湖边散步。微风吹过水面，泛起层层涟漪！".repeat(4);
        let (plan, _) = plan_for(&[fixture::doc(vec![fixture::text_para(&text)])], &st);
        let lines: Vec<&str> = plan.pages[0]
            .ops
            .iter()
            .filter_map(|op| match op {
                DrawOp::TextRun { text, .. } if !text.contains(" / ") => Some(text.as_str()),
                _ => None,
            })
            .collect();
        assert!(
            lines.len() >= 3,
            "窄页宽下中文应当正常换行，实际只有 {} 行：{lines:?}",
            lines.len()
        );
        for line in &lines {
            assert!(
                !line.starts_with(['，', '。', '！']),
                "中文闭标点不该出现在行首：{lines:?}"
            );
        }
    }

    #[test]
    fn multipage_quote_bar_respects_last_page_height() {
        let mut st = style();
        st.include_meta = false;
        let filler: Vec<IrBlock> = (0..36)
            .map(|i| fixture::text_para(&format!("filler line {i}")))
            .collect();
        let mut blocks = filler;
        blocks.push(IrBlock::Quote {
            children: (0..10)
                .map(|i| fixture::text_para(&format!("quoted line {i}")))
                .collect(),
        });

        let (plan, _) = plan_for(&[fixture::doc(blocks)], &st);
        assert!(plan.pages.len() >= 2, "引用应当跨到第二页");

        let last_bar = plan
            .pages
            .last()
            .unwrap()
            .ops
            .iter()
            .find_map(|op| match op {
                DrawOp::Rect {
                    w,
                    h,
                    fill: Some([190, 195, 204]),
                    ..
                } if (*w - 2.2).abs() < 0.01 => Some(*h),
                _ => None,
            })
            .expect("末页应当有引用竖条");

        let margin_pt = (st.page_margin_mm as f32) * (72.0 / 25.4);
        let max_text_y = plan
            .pages
            .last()
            .unwrap()
            .ops
            .iter()
            .filter_map(|op| match op {
                DrawOp::TextRun { baseline, text, .. } if !text.contains(" / ") => Some(*baseline),
                _ => None,
            })
            .fold(margin_pt, f32::max);
        assert!(
            last_bar <= (max_text_y - margin_pt) + st.font_size_pt as f32 * 2.0,
            "末页引用竖条不该拉伸超过末页正文高度：bar_h={last_bar}, text_span={}",
            max_text_y - margin_pt
        );
    }

    #[test]
    fn oversized_table_row_splits_across_pages_with_links() {
        let mut st = style();
        st.include_meta = false;
        let mut cell_blocks: Vec<IrBlock> = (0..45)
            .map(|i| fixture::text_para(&format!("tall cell paragraph {i}")))
            .collect();
        cell_blocks.push(IrBlock::Code {
            language: None,
            text: (0..35)
                .map(|i| format!("let line_{i} = {i};"))
                .collect::<Vec<_>>()
                .join("\n"),
            tokens: vec![],
        });
        cell_blocks.push(fixture::para(vec![IrSpan {
            text: "tail-link".into(),
            href: Some("https://example.com/tail".into()),
            ..Default::default()
        }]));

        let table = IrBlock::Table {
            rows: vec![IrRow {
                cells: vec![
                    fixture::cell(cell_blocks),
                    fixture::cell(vec![fixture::text_para("side")]),
                ],
            }],
        };

        let (plan, _) = plan_for(&[fixture::doc(vec![table])], &st);
        assert!(
            plan.pages.len() >= 2,
            "超过单页高度的表格行应当拆到多页，实际 {} 页",
            plan.pages.len()
        );

        let margin_pt = (st.page_margin_mm as f32) * (72.0 / 25.4);
        let content_bottom = (st.page_height_mm as f32) * (72.0 / 25.4) - margin_pt;
        let mut tail_text_page = None;
        let mut tail_link_page = None;

        for (p_idx, page) in plan.pages.iter().enumerate() {
            assert!(
                page.ops.iter().any(|op| matches!(
                    op,
                    DrawOp::Rect {
                        stroke: Some(_),
                        ..
                    }
                )),
                "第 {p_idx} 页缺少续画的表格边框"
            );
            for op in &page.ops {
                match op {
                    DrawOp::TextRun { baseline, text, .. } if !text.contains(" / ") => {
                        assert!(
                            *baseline <= content_bottom + 2.0,
                            "第 {p_idx} 页文字不该越出页底：baseline={baseline}, bottom={content_bottom}"
                        );
                        if text.contains("tail-link") {
                            tail_text_page = Some(p_idx);
                        }
                    }
                    DrawOp::Rect { y, h, .. } => {
                        assert!(
                            y + h <= content_bottom + 2.0,
                            "第 {p_idx} 页矩形不该越出页底：bottom={}, content_bottom={content_bottom}",
                            y + h
                        );
                    }
                    _ => {}
                }
            }
            for link in &page.links {
                if matches!(&link.target, LinkTarget::Uri(u) if u == "https://example.com/tail") {
                    tail_link_page = Some(p_idx);
                }
            }
        }

        assert!(tail_text_page.is_some(), "末尾链接文字不该被裁掉");
        assert_eq!(
            tail_link_page, tail_text_page,
            "链接热区必须和文字落在同一页"
        );
    }

    #[test]
    fn stacked_links_do_not_overlap_at_tight_line_spacing() {
        let mut st = style();
        st.line_spacing = 1.0;
        st.include_meta = false;
        st.first_line_indent = false;

        let docs = vec![fixture::doc(vec![fixture::para(vec![
            IrSpan {
                text: "FirstLink\n".into(),
                href: Some("https://example.com/1".into()),
                ..Default::default()
            },
            IrSpan {
                text: "SecondLink".into(),
                href: Some("https://example.com/2".into()),
                ..Default::default()
            },
        ])])];
        let (plan, _) = plan_for(&docs, &st);
        assert_eq!(plan.pages[0].links.len(), 2);
        let first = &plan.pages[0].links[0];
        let second = &plan.pages[0].links[1];
        assert!(
            first.y + first.h <= second.y + 0.01,
            "紧行距下相邻两行链接热区不该重叠：first=[{}..{}], second=[{}..{}]",
            first.y,
            first.y + first.h,
            second.y,
            second.y + second.h
        );
    }

    #[test]
    fn variable_font_carries_exact_variation_coords() {
        let plan = rendered_blocks(vec![fixture::para(vec![
            fixture::sp("regular "),
            IrSpan {
                text: "bold".into(),
                bold: true,
                ..Default::default()
            },
        ])]);
        let mut saw_regular_400 = false;
        let mut saw_bold_700 = false;
        for op in &plan.pages[0].ops {
            if let DrawOp::TextRun {
                text, variations, ..
            } = op
            {
                let wght = variations
                    .iter()
                    .find(|(tag, _)| tag == b"wght")
                    .map(|(_, bits)| f32::from_bits(*bits));
                if text.contains("regular") && wght == Some(400.0) {
                    saw_regular_400 = true;
                }
                if text.contains("bold") && wght == Some(700.0) {
                    saw_bold_700 = true;
                }
            }
        }
        assert!(saw_regular_400, "可变字体 Dosis 常规字重应当传入 wght=400");
        assert!(saw_bold_700, "可变字体 Dosis 粗体应当传入 wght=700");
    }

    #[test]
    fn chunk_spans_avoids_orphan_closing_punctuation() {
        let text = format!("{}，后面继续", "字".repeat(4000));
        let chunks = layout::chunk_spans(&[fixture::sp(&text)]);
        assert!(chunks.len() >= 2);
        for chunk in &chunks[1..] {
            let first = chunk.first().and_then(|s| s.text.chars().next()).unwrap();
            assert_ne!(first, '，', "切块后不该让闭标点落在块首");
        }
        let joined: String = chunks
            .iter()
            .flat_map(|c| c.iter().map(|s| s.text.as_str()))
            .collect();
        assert_eq!(joined, text);
    }

    #[test]
    fn layout_wraps_long_urls_sizes_wide_list_markers_and_builds_outline() {
        let mut st = style();
        st.page_width_mm = 90.0;
        st.page_margin_mm = 10.0;
        st.first_line_indent = false;
        st.include_meta = false;

        let long_url = format!("https://example.com/{}", "segment".repeat(14));
        let docs = vec![fixture::doc(vec![
            IrBlock::Heading {
                level: 1,
                spans: vec![fixture::sp("Chapter One")],
            },
            IrBlock::Heading {
                level: 2,
                spans: vec![fixture::sp("Section 1.1")],
            },
            fixture::para(vec![IrSpan {
                text: long_url.clone(),
                href: Some(long_url),
                ..Default::default()
            }]),
            IrBlock::List {
                ordered: true,
                start: 99,
                items: vec![
                    fixture::item(vec![fixture::text_para("ninety-nine")], None),
                    fixture::item(vec![fixture::text_para("one-hundred")], None),
                    fixture::item(vec![fixture::text_para("item-101")], None),
                ],
            },
        ])];

        let (plan, pdf) = plan_for(&docs, &st);

        let url_runs = plan.pages[0]
            .ops
            .iter()
            .filter(|op| {
                matches!(
                    op,
                    DrawOp::TextRun {
                        color: [0x2B, 0x5C, 0xB8],
                        ..
                    }
                )
            })
            .count();
        assert!(
            url_runs >= 2,
            "超长 URL 应当自动换行，实际只有 {url_runs} 段"
        );

        let margin_pt = (st.page_margin_mm as f32) * (72.0 / 25.4);
        let item_x = plan.pages[0]
            .ops
            .iter()
            .find_map(|op| match op {
                DrawOp::TextRun { x, text, .. } if text == "item-101" => Some(*x),
                _ => None,
            })
            .unwrap();
        let marker_x = plan.pages[0]
            .ops
            .iter()
            .find_map(|op| match op {
                DrawOp::TextRun { x, text, .. } if text == "101." => Some(*x),
                _ => None,
            })
            .unwrap();
        assert!(
            item_x > margin_pt + st.font_size_pt as f32 * 1.6 && marker_x >= margin_pt - 0.5,
            "三位序号列表应当自动扩宽缩进：margin={margin_pt}, marker_x={marker_x}, item_x={item_x}"
        );

        assert_eq!(plan.outline.len(), 2);
        assert_eq!(plan.outline[0].level, 1);
        assert_eq!(plan.outline[0].title, "Chapter One");
        assert_eq!(plan.outline[1].level, 2);
        assert_eq!(plan.outline[1].title, "Section 1.1");
        assert!(
            pdf.windows(b"/Outlines".len()).any(|w| w == b"/Outlines"),
            "PDF 应当写入 /Outlines 书签目录"
        );
    }

    #[test]
    fn exif_orientation_parses_both_endiannesses_and_swaps_portrait_dimensions() {
        let with_exif = |ori: u16, little_endian: bool| {
            let mut tiff = Vec::new();
            let push16 = |buf: &mut Vec<u8>, v: u16| {
                buf.extend_from_slice(&if little_endian {
                    v.to_le_bytes()
                } else {
                    v.to_be_bytes()
                });
            };
            let push32 = |buf: &mut Vec<u8>, v: u32| {
                buf.extend_from_slice(&if little_endian {
                    v.to_le_bytes()
                } else {
                    v.to_be_bytes()
                });
            };
            tiff.extend_from_slice(if little_endian { b"II" } else { b"MM" });
            push16(&mut tiff, 42);
            push32(&mut tiff, 8);
            push16(&mut tiff, 1);
            push16(&mut tiff, 0x0112);
            push16(&mut tiff, 3);
            push32(&mut tiff, 1);
            push16(&mut tiff, ori);
            push16(&mut tiff, 0);
            push32(&mut tiff, 0);

            let seg_len = (2 + 6 + tiff.len()) as u16;
            let mut jpg = Vec::with_capacity(fixture::TINY_JPEG.len() + seg_len as usize + 2);
            jpg.extend_from_slice(&[0xFF, 0xD8, 0xFF, 0xE1]);
            jpg.extend_from_slice(&seg_len.to_be_bytes());
            jpg.extend_from_slice(b"Exif\0\0");
            jpg.extend_from_slice(&tiff);
            jpg.extend_from_slice(&fixture::TINY_JPEG[2..]);
            jpg
        };

        let jpg_le6 = with_exif(6, true);
        let jpg_be8 = with_exif(8, false);
        assert_eq!(layout::exif_orientation(&jpg_le6), 6);
        assert_eq!(layout::exif_orientation(&jpg_be8), 8);
        assert_eq!(layout::exif_orientation(fixture::TINY_PNG), 1);

        let dir = temp_dir("exif");
        let path = dir.join("portrait6.jpg");
        std::fs::write(&path, &jpg_le6).unwrap();

        let plan = rendered_blocks(vec![IrBlock::Image {
            path: path.to_string_lossy().into_owned(),
            alt: None,
            width_percent: Some(50),
            is_external: false,
        }]);
        let (w, h, ori) = plan.pages[0]
            .ops
            .iter()
            .find_map(|op| match op {
                DrawOp::Image {
                    w, h, orientation, ..
                } => Some((*w, *h, *orientation)),
                _ => None,
            })
            .expect("应当渲染带 EXIF 的图片");
        assert_eq!(ori, 6);
        assert!(
            h > w,
            "4x3 横像素在 EXIF=6 时应当按 3x4 竖屏排版：w={w}, h={h}"
        );
    }
}
