use std::borrow::Cow;
use std::collections::HashMap;

use anyhow::Result;
use krilla::Data;
use krilla::image::Image as KrillaImage;
use krilla::text::{GlyphId, KrillaGlyph};
use parley::{
    Alignment, AlignmentOptions, FontFamily, FontFamilyName, FontStyle, FontWeight, IndentOptions,
    Layout, LayoutContext, LineHeight, OverflowWrap, StyleProperty, WhiteSpaceCollapse,
};

use crate::ir::{
    IrBlock, IrCell, IrDividerVariant, IrDoc, IrListItem, IrRow, IrSpan, attachment_line,
    code_lines, divider_label, media_width_percent,
};
use crate::pdf::{FontPack, PdfStyle, VarCoords};

const MM_TO_PT: f32 = 72.0 / 25.4;
const PARAGRAPH_CHUNK: usize = 4000;

const COLOR_TEXT: [u8; 3] = [0, 0, 0];
const COLOR_MUTED: [u8; 3] = [120, 120, 120];
const COLOR_QUOTE: [u8; 3] = [107, 118, 134];
const COLOR_QUOTE_BAR: [u8; 3] = [190, 195, 204];
const COLOR_LINK: [u8; 3] = [0x2B, 0x5C, 0xB8];
const COLOR_HIGHLIGHT: [u8; 3] = [0xFF, 0xF0, 0xA0];
const COLOR_INLINE_CODE_BG: [u8; 3] = [0xF2, 0xF3, 0xF5];
const COLOR_CODE_BG: [u8; 3] = [0xF6, 0xF8, 0xFA];
const COLOR_CODE_BORDER: [u8; 3] = [0xE1, 0xE4, 0xE8];
const COLOR_RULE: [u8; 3] = [180, 180, 180];
const COLOR_DOTTED: [u8; 3] = [160, 160, 160];
const COLOR_WAVY: [u8; 3] = [170, 170, 170];
const COLOR_HEADER_BG: [u8; 3] = [0xF6, 0xF8, 0xFA];

const HEADING_SCALES: [f32; 6] = [1.8, 1.5, 1.3, 1.15, 1.05, 1.0];

#[derive(Clone)]
pub(crate) struct OutlineEntry {
    pub(crate) level: u8,
    pub(crate) title: String,
    pub(crate) page: usize,
    pub(crate) y: f32,
}

#[derive(Clone)]
pub(crate) struct RenderedPlan {
    pub(crate) page_w: f32,
    pub(crate) page_h: f32,
    pub(crate) pages: Vec<PagePlan>,
    pub(crate) doc_start_pages: HashMap<String, usize>,
    pub(crate) outline: Vec<OutlineEntry>,
}

#[derive(Clone, Default)]
pub(crate) struct PagePlan {
    pub(crate) ops: Vec<DrawOp>,
    pub(crate) links: Vec<LinkOp>,
}

#[derive(Clone)]
pub(crate) enum DrawOp {
    TextRun {
        x: f32,
        baseline: f32,
        font_size: f32,
        face_index: u32,
        variations: VarCoords,
        synthetic_bold: bool,
        skew_tan: f32,
        color: [u8; 3],
        glyphs: Vec<KrillaGlyph>,
        text: String,
    },
    Rect {
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        fill: Option<[u8; 3]>,
        stroke: Option<([u8; 3], f32)>,
    },
    Line {
        x1: f32,
        y1: f32,
        x2: f32,
        y2: f32,
        color: [u8; 3],
        width: f32,
        dash: Option<Vec<f32>>,
    },
    WavyLine {
        x: f32,
        y: f32,
        width: f32,
        color: [u8; 3],
        stroke_width: f32,
    },
    Image {
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        orientation: u8,
        image: KrillaImage,
    },
}

impl DrawOp {
    fn translate(&mut self, dx: f32, dy: f32) {
        match self {
            DrawOp::TextRun { x, baseline, .. } => {
                *x += dx;
                *baseline += dy;
            }
            DrawOp::Rect { x, y, .. } | DrawOp::Image { x, y, .. } => {
                *x += dx;
                *y += dy;
            }
            DrawOp::Line { x1, y1, x2, y2, .. } => {
                *x1 += dx;
                *y1 += dy;
                *x2 += dx;
                *y2 += dy;
            }
            DrawOp::WavyLine { x, y, .. } => {
                *x += dx;
                *y += dy;
            }
        }
    }

    fn y_bounds(&self) -> (f32, f32) {
        match self {
            DrawOp::TextRun {
                baseline,
                font_size,
                ..
            } => (baseline - font_size * 0.98, baseline + font_size * 0.35),
            DrawOp::Rect { y, h, .. } | DrawOp::Image { y, h, .. } => (*y, y + h),
            DrawOp::Line { y1, y2, .. } => (y1.min(*y2), y1.max(*y2)),
            DrawOp::WavyLine { y, .. } => (y - 1.5, y + 1.5),
        }
    }
}

#[derive(Clone)]
pub(crate) enum LinkTarget {
    Uri(String),
    DocId(String),
}

#[derive(Clone)]
pub(crate) struct LinkOp {
    pub(crate) x: f32,
    pub(crate) y: f32,
    pub(crate) w: f32,
    pub(crate) h: f32,
    pub(crate) target: LinkTarget,
}

impl LinkOp {
    fn translate(&mut self, dx: f32, dy: f32) {
        self.x += dx;
        self.y += dy;
    }
}

#[derive(Clone, PartialEq, Eq, Debug)]
struct TextBrush {
    color: [u8; 3],
    bg: Option<[u8; 3]>,
    bold: bool,
    italic: bool,
    underline: bool,
    strike: bool,
    href: Option<String>,
    diary_link_id: Option<String>,
}

impl Default for TextBrush {
    fn default() -> Self {
        Self {
            color: COLOR_TEXT,
            bg: None,
            bold: false,
            italic: false,
            underline: false,
            strike: false,
            href: None,
            diary_link_id: None,
        }
    }
}

impl TextBrush {
    fn link_target(&self) -> Option<LinkTarget> {
        self.diary_link_id
            .clone()
            .map(LinkTarget::DocId)
            .or_else(|| self.href.clone().map(LinkTarget::Uri))
    }
}

#[derive(Clone, Copy)]
struct FlowCtx {
    x: f32,
    width: f32,
    first_line_indent: bool,
    default_color: [u8; 3],
    force_bold: bool,
    align: Alignment,
    list_depth: usize,
}

struct Paginator<'a> {
    style: &'a PdfStyle,
    fonts: &'a mut FontPack,
    layout_cx: LayoutContext<TextBrush>,
    cancelled: &'a dyn Fn() -> bool,
    font_size: f32,
    line_spacing: f32,
    page_h: f32,
    margin: f32,
    content_x: f32,
    content_y: f32,
    content_w: f32,
    content_h: f32,
    content_bottom: f32,
    paginated: bool,
    pages: Vec<PagePlan>,
    outline: Vec<OutlineEntry>,
    y: f32,
}

pub(crate) fn layout_document(
    docs: &[IrDoc],
    style: &PdfStyle,
    fonts: &mut FontPack,
    cancelled: &dyn Fn() -> bool,
) -> Result<RenderedPlan> {
    let page_w = (style.page_width_mm as f32 * MM_TO_PT).max(72.0);
    let page_h = (style.page_height_mm as f32 * MM_TO_PT).max(72.0);
    let margin = (style.page_margin_mm as f32 * MM_TO_PT).clamp(0.0, page_w.min(page_h) * 0.45);
    let content_x = margin;
    let content_y = margin;
    let content_w = (page_w - 2.0 * margin).max(1.0);
    let content_h = (page_h - 2.0 * margin).max(1.0);

    let mut paginator = Paginator {
        style,
        fonts,
        layout_cx: LayoutContext::new(),
        cancelled,
        font_size: (style.font_size_pt as f32).clamp(4.0, 144.0),
        line_spacing: (style.line_spacing as f32).clamp(1.0, 4.0),
        page_h,
        margin,
        content_x,
        content_y,
        content_w,
        content_h,
        content_bottom: content_y + content_h,
        paginated: true,
        pages: vec![PagePlan::default()],
        outline: Vec::new(),
        y: content_y,
    };

    let mut doc_start_pages = HashMap::with_capacity(docs.len());
    let root_ctx = FlowCtx {
        x: content_x,
        width: content_w,
        first_line_indent: style.first_line_indent,
        default_color: COLOR_TEXT,
        force_bold: false,
        align: Alignment::Start,
        list_depth: 0,
    };

    for (i, doc) in docs.iter().enumerate() {
        paginator.check_cancelled()?;
        if i > 0 {
            paginator.new_page();
        }
        doc_start_pages.insert(doc.id.clone(), paginator.current_page_idx());

        if style.include_meta {
            let meta = doc.meta_line();
            if !meta.is_empty() {
                paginator.layout_muted_line(&meta, root_ctx)?;
                paginator.y += paginator.font_size * 0.6;
            }
        }
        paginator.layout_blocks(&doc.blocks, root_ctx)?;
    }

    paginator.stamp_page_numbers()?;

    Ok(RenderedPlan {
        page_w,
        page_h,
        pages: paginator.pages,
        doc_start_pages,
        outline: paginator.outline,
    })
}

impl<'a> Paginator<'a> {
    fn check_cancelled(&self) -> Result<()> {
        if (self.cancelled)() {
            anyhow::bail!("cancelled");
        }
        Ok(())
    }

    fn current_page_idx(&self) -> usize {
        self.pages.len() - 1
    }

    fn current_page_mut(&mut self) -> &mut PagePlan {
        self.pages.last_mut().unwrap()
    }

    fn new_page(&mut self) {
        self.pages.push(PagePlan::default());
        self.y = self.content_y;
    }

    fn ensure_space(&mut self, needed: f32) {
        if self.paginated && self.y + needed > self.content_bottom && self.y > self.content_y {
            self.new_page();
        }
    }

    fn layout_blocks(&mut self, blocks: &[IrBlock], ctx: FlowCtx) -> Result<()> {
        for block in blocks {
            self.check_cancelled()?;
            self.layout_block(block, ctx)?;
        }
        Ok(())
    }

    fn layout_block(&mut self, block: &IrBlock, ctx: FlowCtx) -> Result<()> {
        match block {
            IrBlock::Paragraph { spans } => self.layout_paragraph(spans, ctx),
            IrBlock::Heading { level, spans } => self.layout_heading(*level, spans, ctx),
            IrBlock::List {
                ordered,
                start,
                items,
            } => self.layout_list(*ordered, *start, items, ctx),
            IrBlock::Quote { children } => self.layout_quote(children, ctx),
            IrBlock::Code { text, tokens, .. } => self.layout_code(text, tokens, ctx),
            IrBlock::Divider { variant, label } => {
                self.layout_divider(*variant, label.as_deref(), ctx);
                Ok(())
            }
            IrBlock::Image {
                path,
                width_percent,
                is_external,
                ..
            } => self.layout_image(path, *width_percent, *is_external, ctx),
            IrBlock::Media {
                kind,
                name,
                filename,
                cover_path,
                width_percent,
                ..
            } => {
                if let Some(cover) = cover_path.as_deref() {
                    self.layout_image(cover, Some(width_percent.unwrap_or(60)), false, ctx)?;
                }
                let label = if kind == "video" {
                    &self.style.video_label
                } else {
                    &self.style.audio_label
                };
                let line = format!("[{label}] {}", name.as_deref().unwrap_or(filename));
                self.layout_muted_line(&line, ctx)?;
                self.y += self.font_size * 0.35;
                Ok(())
            }
            IrBlock::Attachment { name, size, .. } => {
                let line = attachment_line(&self.style.attachment_label, name, *size);
                self.layout_muted_line(&line, ctx)?;
                self.y += self.font_size * 0.35;
                Ok(())
            }
            IrBlock::Table { rows } => self.layout_table(rows, ctx),
        }
    }

    fn layout_muted_line(&mut self, text: &str, ctx: FlowCtx) -> Result<()> {
        let (full, layout) = self.shape_plain(
            text,
            self.font_size * 0.85,
            self.line_spacing,
            ctx.width,
            COLOR_MUTED,
            ctx.align,
        );
        self.emit_layout_lines(&layout, &full, ctx.x)
    }

    fn layout_paragraph(&mut self, spans: &[IrSpan], ctx: FlowCtx) -> Result<()> {
        if spans.iter().all(|s| s.text.is_empty()) {
            let h = self.font_size * self.line_spacing;
            self.ensure_space(h);
            self.y += h;
            return Ok(());
        }

        let chunks = chunk_spans(spans);
        for (idx, chunk) in chunks.iter().enumerate() {
            self.check_cancelled()?;
            let indent = if idx == 0 && ctx.first_line_indent {
                2.0 * self.font_size
            } else {
                0.0
            };
            let (full, layout) = self.shape_spans(
                chunk,
                self.font_size,
                self.line_spacing,
                ctx.width,
                indent,
                ctx.default_color,
                ctx.force_bold,
                ctx.align,
            );
            self.emit_layout_lines(&layout, &full, ctx.x)?;
        }
        self.y += self.font_size * 0.45;
        Ok(())
    }

    fn layout_heading(&mut self, level: u32, spans: &[IrSpan], ctx: FlowCtx) -> Result<()> {
        let scale = HEADING_SCALES[(level.clamp(1, 6) - 1) as usize];
        let heading_size = self.font_size * scale;

        if self.y > self.content_y {
            self.y += self.font_size * 0.65;
        }
        let (full, layout) = self.shape_spans(
            spans,
            heading_size,
            1.3,
            ctx.width,
            0.0,
            ctx.default_color,
            true,
            ctx.align,
        );

        let first_h = layout
            .lines()
            .next()
            .map_or(heading_size * 1.3, |l| l.metrics().line_height);
        self.ensure_space(first_h + self.font_size * self.line_spacing);
        if self.paginated {
            let title = full.trim();
            if !title.is_empty() {
                self.outline.push(OutlineEntry {
                    level: level.clamp(1, 6) as u8,
                    title: title.to_string(),
                    page: self.current_page_idx(),
                    y: self.y,
                });
            }
        }
        self.emit_layout_lines(&layout, &full, ctx.x)?;
        self.y += self.font_size * 0.35;
        Ok(())
    }

    fn layout_list(
        &mut self,
        ordered: bool,
        start: u32,
        items: &[IrListItem],
        ctx: FlowCtx,
    ) -> Result<()> {
        let indent = if ordered && !items.is_empty() {
            let max_label = format!("{}.", start.saturating_add(items.len() as u32 - 1));
            let (_, layout) = self.shape_plain(
                &max_label,
                self.font_size,
                self.line_spacing,
                f32::MAX,
                ctx.default_color,
                Alignment::Start,
            );
            (layout.width() + self.font_size * 0.45).max(self.font_size * 1.6)
        } else {
            self.font_size * 1.6
        };
        let child_ctx = FlowCtx {
            x: ctx.x + indent,
            width: (ctx.width - indent).max(self.font_size * 2.0),
            first_line_indent: false,
            list_depth: ctx.list_depth + 1,
            ..ctx
        };

        for (i, item) in items.iter().enumerate() {
            self.check_cancelled()?;
            let line_h = self.font_size * self.line_spacing;
            self.ensure_space(line_h);

            let marker_page = self.current_page_idx();
            let marker_top = self.y;
            let mid_y = marker_top + line_h * 0.5;

            if let Some(checked) = item.checked {
                let sz = self.font_size * 0.72;
                let bx = ctx.x + indent - sz - self.font_size * 0.45;
                let by = mid_y - sz * 0.5;
                let fill = if checked { Some([55, 65, 81]) } else { None };
                self.pages[marker_page].ops.push(DrawOp::Rect {
                    x: bx,
                    y: by,
                    w: sz,
                    h: sz,
                    fill,
                    stroke: Some(([55, 65, 81], 0.65)),
                });
                if checked {
                    self.pages[marker_page].ops.push(DrawOp::Line {
                        x1: bx + sz * 0.22,
                        y1: by + sz * 0.52,
                        x2: bx + sz * 0.44,
                        y2: by + sz * 0.74,
                        color: [255, 255, 255],
                        width: 0.9,
                        dash: None,
                    });
                    self.pages[marker_page].ops.push(DrawOp::Line {
                        x1: bx + sz * 0.44,
                        y1: by + sz * 0.74,
                        x2: bx + sz * 0.80,
                        y2: by + sz * 0.28,
                        color: [255, 255, 255],
                        width: 0.9,
                        dash: None,
                    });
                }
            } else if ordered {
                let label = format!("{}.", start + i as u32);
                let (full, layout) = self.shape_plain(
                    &label,
                    self.font_size,
                    self.line_spacing,
                    indent - self.font_size * 0.35,
                    ctx.default_color,
                    Alignment::Right,
                );
                if let Some(line) = layout.lines().next() {
                    collect_line_ops(
                        &line,
                        &full,
                        ctx.x,
                        marker_top,
                        &mut self.pages[marker_page].ops,
                        None,
                    );
                }
            } else {
                let r = self.font_size * 0.26;
                let bx = ctx.x + indent - self.font_size * 0.75;
                let by = mid_y - r * 0.5;
                let (fill, stroke) = match ctx.list_depth % 3 {
                    0 => (Some(ctx.default_color), None),
                    1 => (None, Some((ctx.default_color, 0.7))),
                    _ => (Some(ctx.default_color), None),
                };
                self.pages[marker_page].ops.push(DrawOp::Rect {
                    x: bx,
                    y: by,
                    w: r,
                    h: r,
                    fill,
                    stroke,
                });
            }

            if item.children.is_empty() {
                self.y += line_h;
            } else {
                self.layout_blocks(&item.children, child_ctx)?;
            }
        }
        Ok(())
    }

    fn layout_quote(&mut self, children: &[IrBlock], ctx: FlowCtx) -> Result<()> {
        let pad_left = self.font_size * 1.1;
        let child_ctx = FlowCtx {
            x: ctx.x + pad_left,
            width: (ctx.width - pad_left).max(self.font_size * 2.0),
            first_line_indent: false,
            default_color: COLOR_QUOTE,
            ..ctx
        };

        let start_page = self.current_page_idx();
        let start_ops_len = self.pages[start_page].ops.len();
        let start_y = self.y;
        self.layout_blocks(children, child_ctx)?;
        let end_page = self.current_page_idx();
        let first_bar_page =
            if end_page > start_page && self.pages[start_page].ops.len() == start_ops_len {
                start_page + 1
            } else {
                start_page
            };
        let first_bar_y = if first_bar_page == start_page {
            start_y
        } else {
            self.content_y
        };
        let end_min = if end_page == first_bar_page {
            first_bar_y
        } else {
            self.content_y
        };
        let end_y = (self.y - self.font_size * 0.35).max(end_min);

        for p in first_bar_page..=end_page {
            let top = if p == first_bar_page {
                first_bar_y
            } else {
                self.content_y
            };
            let bot = if p == end_page {
                end_y
            } else {
                self.content_bottom
            };
            if bot > top {
                self.pages[p].ops.push(DrawOp::Rect {
                    x: ctx.x + 2.0,
                    y: top,
                    w: 2.2,
                    h: bot - top,
                    fill: Some(COLOR_QUOTE_BAR),
                    stroke: None,
                });
            }
        }
        self.y += self.font_size * 0.15;
        Ok(())
    }

    fn layout_code(
        &mut self,
        text: &str,
        tokens: &[crate::ir::IrCodeToken],
        ctx: FlowCtx,
    ) -> Result<()> {
        let code_size = self.font_size * 0.88;
        let pad_x = 8.0_f32;
        let pad_y = 6.0_f32;
        let inner_w = (ctx.width - 2.0 * pad_x).max(self.font_size * 2.0);
        let lines = code_lines(text, tokens);
        let empty_line_h = code_size * 1.35;

        self.ensure_space(empty_line_h + 2.0 * pad_y);

        struct Segment {
            page: usize,
            insert_at: usize,
            top: f32,
            bottom: f32,
        }

        let mut segments: Vec<Segment> = Vec::new();
        let start_segment = |p: &mut Paginator<'a>, segments: &mut Vec<Segment>| {
            let page = p.current_page_idx();
            let insert_at = p.pages[page].ops.len();
            let top = p.y;
            p.y += pad_y;
            segments.push(Segment {
                page,
                insert_at,
                top,
                bottom: p.y,
            });
        };

        start_segment(self, &mut segments);

        for line_pieces in lines {
            self.check_cancelled()?;
            if line_pieces.iter().all(|p| p.text.is_empty()) {
                if self.paginated && self.y + empty_line_h + pad_y > self.content_bottom {
                    segments.last_mut().unwrap().bottom = self.y + pad_y;
                    self.new_page();
                    start_segment(self, &mut segments);
                }
                self.y += empty_line_h;
                segments.last_mut().unwrap().bottom = self.y;
                continue;
            }

            let mut full = String::new();
            let mut ranges = Vec::with_capacity(line_pieces.len());
            for piece in &line_pieces {
                let start = full.len();
                full.push_str(&piece.text);
                let end = full.len();
                if end > start {
                    let c = piece.color;
                    let brush = TextBrush {
                        color: [
                            ((c >> 16) & 0xFF) as u8,
                            ((c >> 8) & 0xFF) as u8,
                            (c & 0xFF) as u8,
                        ],
                        bold: piece.bold,
                        italic: piece.italic,
                        ..Default::default()
                    };
                    ranges.push((start..end, brush));
                }
            }

            let mut builder =
                self.layout_cx
                    .ranged_builder(&mut self.fonts.font_cx, &full, 1.0, false);
            builder.push_default(StyleProperty::FontFamily(FontFamily::Single(
                FontFamilyName::Named(Cow::Borrowed(&self.fonts.family_name)),
            )));
            builder.push_default(StyleProperty::FontSize(code_size));
            builder.push_default(StyleProperty::LineHeight(LineHeight::FontSizeRelative(
                1.35,
            )));
            builder.push_default(StyleProperty::WhiteSpaceCollapse(
                WhiteSpaceCollapse::Preserve,
            ));
            builder.push_default(StyleProperty::OverflowWrap(OverflowWrap::Anywhere));
            for (range, brush) in ranges {
                if brush.bold {
                    builder.push(StyleProperty::FontWeight(FontWeight::BOLD), range.clone());
                }
                if brush.italic {
                    builder.push(StyleProperty::FontStyle(FontStyle::Italic), range.clone());
                }
                builder.push(StyleProperty::Brush(brush), range);
            }
            let mut layout = builder.build(&full);
            layout.break_all_lines(Some(inner_w));

            for line in layout.lines() {
                let h = line.metrics().line_height;
                if self.paginated
                    && self.y + h + pad_y > self.content_bottom
                    && self.y > self.content_y + pad_y
                {
                    segments.last_mut().unwrap().bottom = self.y + pad_y;
                    self.new_page();
                    start_segment(self, &mut segments);
                }
                let y = self.y;
                collect_line_ops(
                    &line,
                    &full,
                    ctx.x + pad_x,
                    y,
                    &mut self.current_page_mut().ops,
                    None,
                );
                self.y += h;
                segments.last_mut().unwrap().bottom = self.y;
            }
        }

        self.y += pad_y;
        segments.last_mut().unwrap().bottom = self.y;

        for seg in segments {
            let h = (seg.bottom - seg.top).max(empty_line_h);
            self.pages[seg.page].ops.insert(
                seg.insert_at,
                DrawOp::Rect {
                    x: ctx.x,
                    y: seg.top,
                    w: ctx.width,
                    h,
                    fill: Some(COLOR_CODE_BG),
                    stroke: Some((COLOR_CODE_BORDER, 0.5)),
                },
            );
        }

        self.y += self.font_size * 0.45;
        Ok(())
    }

    fn layout_divider(&mut self, variant: IrDividerVariant, label: Option<&str>, ctx: FlowCtx) {
        let v_pad = self.font_size * 0.45;
        let band_h = self.font_size.max(10.0);
        self.ensure_space(band_h + 2.0 * v_pad);
        self.y += v_pad;
        let mid_y = self.y + band_h * 0.5;
        let x1 = ctx.x;
        let x2 = ctx.x + ctx.width;
        let rule = |a, b, y| DrawOp::Line {
            x1: a,
            y1: y,
            x2: b,
            y2: y,
            color: COLOR_RULE,
            width: 0.5,
            dash: None,
        };

        match variant {
            IrDividerVariant::Solid => self.current_page_mut().ops.push(rule(x1, x2, mid_y)),
            IrDividerVariant::Dashed => {
                self.current_page_mut().ops.push(DrawOp::Line {
                    x1,
                    y1: mid_y,
                    x2,
                    y2: mid_y,
                    color: COLOR_RULE,
                    width: 0.6,
                    dash: Some(vec![4.0, 3.0]),
                });
            }
            IrDividerVariant::Dotted => {
                self.current_page_mut().ops.push(DrawOp::Line {
                    x1,
                    y1: mid_y,
                    x2,
                    y2: mid_y,
                    color: COLOR_DOTTED,
                    width: 1.0,
                    dash: Some(vec![1.0, 2.5]),
                });
            }
            IrDividerVariant::Double => {
                for dy in [-1.0_f32, 1.0_f32] {
                    self.current_page_mut().ops.push(rule(x1, x2, mid_y + dy));
                }
            }
            IrDividerVariant::Wavy => {
                self.current_page_mut().ops.push(DrawOp::WavyLine {
                    x: x1,
                    y: mid_y,
                    width: ctx.width,
                    color: COLOR_WAVY,
                    stroke_width: 0.6,
                });
            }
            IrDividerVariant::Text => match divider_label(variant, label) {
                Some(text) => {
                    let (full, layout) = self.shape_plain(
                        text,
                        self.font_size * 0.85,
                        1.2,
                        ctx.width * 0.8,
                        COLOR_MUTED,
                        Alignment::Start,
                    );
                    let tw = layout.width().min(ctx.width * 0.8);
                    let gap = self.font_size * 0.8;
                    let text_x = ctx.x + (ctx.width - tw) * 0.5;
                    let left_end = (text_x - gap).max(x1);
                    let right_start = (text_x + tw + gap).min(x2);

                    let ops = &mut self.current_page_mut().ops;
                    ops.push(rule(x1, left_end, mid_y));
                    if let Some(line) = layout.lines().next() {
                        let line_top = mid_y - line.metrics().line_height * 0.5;
                        collect_line_ops(&line, &full, text_x, line_top, ops, None);
                    }
                    ops.push(rule(right_start, x2, mid_y));
                }
                None => self.current_page_mut().ops.push(rule(x1, x2, mid_y)),
            },
        }

        self.y += band_h + v_pad;
    }

    fn layout_image(
        &mut self,
        path: &str,
        width_percent: Option<u32>,
        is_external: bool,
        ctx: FlowCtx,
    ) -> Result<()> {
        if is_external {
            return self.layout_paragraph(
                &[IrSpan {
                    text: path.to_string(),
                    href: Some(path.to_string()),
                    ..Default::default()
                }],
                FlowCtx {
                    first_line_indent: false,
                    ..ctx
                },
            );
        }

        let Ok(bytes) = std::fs::read(path) else {
            return Ok(());
        };
        let orientation = exif_orientation(&bytes);
        let Some(image) = decode_krilla_image(bytes) else {
            return Ok(());
        };
        let (raw_w, raw_h) = image.size();
        if raw_w == 0 || raw_h == 0 {
            return Ok(());
        }
        let (px_w, px_h) = if orientation >= 5 {
            (raw_h, raw_w)
        } else {
            (raw_w, raw_h)
        };

        let pct = media_width_percent(width_percent) as f32 / 100.0;
        let aspect = px_h as f32 / px_w as f32;
        let mut disp_w = (ctx.width * pct).max(1.0);
        let mut disp_h = disp_w * aspect;
        if disp_h > self.content_h {
            disp_h = self.content_h;
            disp_w = (disp_h / aspect).max(1.0);
        }

        self.ensure_space(disp_h);
        let y = self.y;
        self.current_page_mut().ops.push(DrawOp::Image {
            x: ctx.x,
            y,
            w: disp_w,
            h: disp_h,
            orientation,
            image,
        });
        self.y += disp_h + self.font_size * 0.4;
        Ok(())
    }

    fn layout_table(&mut self, rows: &[IrRow], ctx: FlowCtx) -> Result<()> {
        if rows.is_empty() {
            return Ok(());
        }

        let (mut placed, num_cols) = place_table_cells(rows);
        let col_w = ctx.width / num_cols as f32;
        let pad_x = 5.0_f32;
        let pad_y = 4.0_f32;
        let min_row_h = self.font_size * self.line_spacing + 2.0 * pad_y;

        for pc in &mut placed {
            self.check_cancelled()?;
            let cell_w = col_w * pc.colspan as f32;
            let inner_w = (cell_w - 2.0 * pad_x).max(self.font_size);
            let align = match pc.cell.align.as_deref() {
                Some("center") => Alignment::Center,
                Some("right") => Alignment::Right,
                Some("justify") => Alignment::Justify,
                _ => Alignment::Start,
            };

            let mut sub = Paginator {
                style: self.style,
                fonts: self.fonts,
                layout_cx: LayoutContext::new(),
                cancelled: self.cancelled,
                font_size: self.font_size,
                line_spacing: self.line_spacing,
                page_h: f32::MAX,
                margin: 0.0,
                content_x: 0.0,
                content_y: 0.0,
                content_w: inner_w,
                content_h: (self.content_h - 2.0 * pad_y).max(1.0),
                content_bottom: f32::MAX,
                paginated: false,
                pages: vec![PagePlan::default()],
                outline: Vec::new(),
                y: 0.0,
            };

            let cell_ctx = FlowCtx {
                x: 0.0,
                width: inner_w,
                first_line_indent: false,
                default_color: ctx.default_color,
                force_bold: pc.cell.header,
                align,
                list_depth: 0,
            };
            sub.layout_blocks(&pc.cell.children, cell_ctx)?;

            let mut page = sub.pages.pop().unwrap();
            let content_h = (sub.y - self.font_size * 0.35).max(0.0);
            pc.min_height = (content_h + 2.0 * pad_y).max(min_row_h);
            pc.ops = std::mem::take(&mut page.ops);
            pc.links = std::mem::take(&mut page.links);
        }

        let (row_heights, bands) = resolve_row_heights_and_bands(&placed, rows.len(), min_row_h);

        for band in bands {
            self.check_cancelled()?;
            let band_h: f32 = row_heights[band.clone()].iter().sum();

            if !self.paginated || band_h <= self.content_h {
                self.ensure_space(band_h);
                let band_top = self.y;

                for pc in placed.iter_mut().filter(|c| band.contains(&c.row)) {
                    let cx = ctx.x + pc.col as f32 * col_w;
                    let cy = band_top + row_heights[band.start..pc.row].iter().sum::<f32>();
                    let cw = col_w * pc.colspan as f32;
                    let ch: f32 = row_heights[pc.row..pc.row + pc.rowspan].iter().sum();

                    let page = self.current_page_mut();
                    page.ops.push(DrawOp::Rect {
                        x: cx,
                        y: cy,
                        w: cw,
                        h: ch,
                        fill: pc.cell.header.then_some(COLOR_HEADER_BG),
                        stroke: Some((COLOR_RULE, 0.5)),
                    });

                    for op in &mut pc.ops {
                        op.translate(cx + pad_x, cy + pad_y);
                    }
                    for link in &mut pc.links {
                        link.translate(cx + pad_x, cy + pad_y);
                    }
                    page.ops.append(&mut pc.ops);
                    page.links.append(&mut pc.links);
                }

                self.y += band_h;
            } else {
                self.emit_oversized_table_band(
                    &mut placed,
                    &band,
                    &row_heights,
                    band_h,
                    ctx.x,
                    col_w,
                    pad_x,
                    pad_y,
                )?;
            }
        }

        self.y += self.font_size * 0.45;
        Ok(())
    }

    #[allow(clippy::too_many_arguments)]
    fn emit_oversized_table_band(
        &mut self,
        placed: &mut [PlacedCell<'_>],
        band: &std::ops::Range<usize>,
        row_heights: &[f32],
        band_h: f32,
        table_x: f32,
        col_w: f32,
        pad_x: f32,
        pad_y: f32,
    ) -> Result<()> {
        if self.y > self.content_y {
            self.new_page();
        }

        struct BandCell {
            cx: f32,
            cw: f32,
            top: f32,
            bot: f32,
            header: bool,
            ops: Vec<(f32, f32, DrawOp)>,
            links: Vec<(f32, f32, LinkOp)>,
        }

        let mut band_cells: Vec<BandCell> = placed
            .iter_mut()
            .filter(|c| band.contains(&c.row))
            .map(|pc| {
                let top: f32 = row_heights[band.start..pc.row].iter().sum();
                let ch: f32 = row_heights[pc.row..pc.row + pc.rowspan].iter().sum();
                let ops = std::mem::take(&mut pc.ops)
                    .into_iter()
                    .map(|op| {
                        let (ot, ob) = op.y_bounds();
                        (ot + top + pad_y, ob + top + pad_y, op)
                    })
                    .collect();
                let links = std::mem::take(&mut pc.links)
                    .into_iter()
                    .map(|link| {
                        let lt = link.y + top + pad_y;
                        (lt, lt + link.h, link)
                    })
                    .collect();
                BandCell {
                    cx: table_x + pc.col as f32 * col_w,
                    cw: col_w * pc.colspan as f32,
                    top,
                    bot: top + ch,
                    header: pc.cell.header,
                    ops,
                    links,
                }
            })
            .collect();

        let mut slice_start = 0.0_f32;
        while slice_start < band_h {
            self.check_cancelled()?;
            let avail = (self.content_bottom - self.y).max(1.0);
            let mut slice_end = (slice_start + avail).min(band_h);

            if slice_end < band_h {
                let mut snapped = slice_end;
                for bc in &band_cells {
                    for &(ot, ob, ref op) in &bc.ops {
                        if !matches!(op, DrawOp::Rect { .. })
                            && ot > slice_start + 1.0
                            && ot < snapped
                            && ob > snapped
                        {
                            snapped = ot;
                        }
                    }
                    for &(lt, lb, _) in &bc.links {
                        if lt > slice_start + 1.0 && lt < snapped && lb > snapped {
                            snapped = lt;
                        }
                    }
                }
                if snapped > slice_start + 1.0 {
                    slice_end = snapped;
                }
            }

            let slice_h = slice_end - slice_start;
            let page_y = self.y;
            let page = self.current_page_mut();

            for bc in &mut band_cells {
                let vis_top = bc.top.max(slice_start);
                let vis_bot = bc.bot.min(slice_end);
                if vis_bot > vis_top {
                    page.ops.push(DrawOp::Rect {
                        x: bc.cx,
                        y: page_y + (vis_top - slice_start),
                        w: bc.cw,
                        h: vis_bot - vis_top,
                        fill: bc.header.then_some(COLOR_HEADER_BG),
                        stroke: Some((COLOR_RULE, 0.5)),
                    });
                }

                let dy = page_y + bc.top + pad_y - slice_start;
                let mut rem_ops = Vec::new();
                for (ot, ob, mut op) in std::mem::take(&mut bc.ops) {
                    if ot >= slice_end {
                        rem_ops.push((ot, ob, op));
                        continue;
                    }
                    if let DrawOp::Rect {
                        x,
                        y,
                        w,
                        h,
                        fill,
                        stroke,
                    } = op
                        && ob > slice_end
                    {
                        let clip_h = (slice_end - ot).max(0.0);
                        if clip_h > 0.0 {
                            page.ops.push(DrawOp::Rect {
                                x: x + bc.cx + pad_x,
                                y: y + dy,
                                w,
                                h: clip_h,
                                fill,
                                stroke,
                            });
                        }
                        let rem_h = h - clip_h;
                        if rem_h > 0.0 {
                            rem_ops.push((
                                slice_end,
                                ob,
                                DrawOp::Rect {
                                    x,
                                    y: y + clip_h,
                                    w,
                                    h: rem_h,
                                    fill,
                                    stroke,
                                },
                            ));
                        }
                        continue;
                    }
                    op.translate(bc.cx + pad_x, dy);
                    page.ops.push(op);
                }
                bc.ops = rem_ops;

                let mut rem_links = Vec::new();
                for (lt, lb, mut link) in std::mem::take(&mut bc.links) {
                    if (lt + lb) * 0.5 < slice_end {
                        link.translate(bc.cx + pad_x, dy);
                        page.links.push(link);
                    } else {
                        rem_links.push((lt, lb, link));
                    }
                }
                bc.links = rem_links;
            }

            self.y += slice_h;
            slice_start = slice_end;
            if slice_start < band_h {
                self.new_page();
            }
        }
        Ok(())
    }

    fn shape_plain(
        &mut self,
        text: &str,
        font_size: f32,
        line_spacing: f32,
        max_width: f32,
        color: [u8; 3],
        align: Alignment,
    ) -> (String, Layout<TextBrush>) {
        let span = IrSpan {
            text: text.to_string(),
            ..Default::default()
        };
        self.shape_spans(
            &[span],
            font_size,
            line_spacing,
            max_width,
            0.0,
            color,
            false,
            align,
        )
    }

    #[allow(clippy::too_many_arguments)]
    fn shape_spans(
        &mut self,
        spans: &[IrSpan],
        base_font_size: f32,
        line_spacing: f32,
        max_width: f32,
        first_line_indent: f32,
        default_color: [u8; 3],
        force_bold: bool,
        align: Alignment,
    ) -> (String, Layout<TextBrush>) {
        let mut full = String::new();
        let mut ranges: Vec<(std::ops::Range<usize>, TextBrush, bool)> =
            Vec::with_capacity(spans.len());

        for span in spans {
            if span.text.is_empty() {
                continue;
            }
            let start = full.len();
            full.push_str(&span.text);
            let end = full.len();

            let is_link = span.diary_link_id.is_some() || span.href.is_some();
            let color = if is_link { COLOR_LINK } else { default_color };
            let bg = if span.highlight {
                Some(COLOR_HIGHLIGHT)
            } else if span.code {
                Some(COLOR_INLINE_CODE_BG)
            } else {
                None
            };
            let brush = TextBrush {
                color,
                bg,
                bold: span.bold || force_bold,
                italic: span.italic,
                underline: span.underline,
                strike: span.strike,
                href: if span.diary_link_id.is_some() {
                    None
                } else {
                    span.href.clone()
                },
                diary_link_id: span.diary_link_id.clone(),
            };
            ranges.push((start..end, brush, span.code));
        }

        let mut builder = self
            .layout_cx
            .ranged_builder(&mut self.fonts.font_cx, &full, 1.0, false);
        builder.push_default(StyleProperty::FontFamily(FontFamily::Single(
            FontFamilyName::Named(Cow::Borrowed(&self.fonts.family_name)),
        )));
        builder.push_default(StyleProperty::Locale(
            parley::style::Language::parse("zh").ok(),
        ));
        builder.push_default(StyleProperty::FontSize(base_font_size));
        builder.push_default(StyleProperty::LineHeight(LineHeight::FontSizeRelative(
            line_spacing,
        )));
        builder.push_default(StyleProperty::WhiteSpaceCollapse(
            WhiteSpaceCollapse::Preserve,
        ));
        builder.push_default(StyleProperty::OverflowWrap(OverflowWrap::Anywhere));
        if force_bold {
            builder.push_default(StyleProperty::FontWeight(FontWeight::BOLD));
        }
        builder.push_default(StyleProperty::Brush(TextBrush {
            color: default_color,
            bold: force_bold,
            ..Default::default()
        }));

        for (range, brush, is_code) in ranges {
            if brush.bold {
                builder.push(StyleProperty::FontWeight(FontWeight::BOLD), range.clone());
            }
            if brush.italic {
                builder.push(StyleProperty::FontStyle(FontStyle::Italic), range.clone());
            }
            if is_code {
                builder.push(StyleProperty::FontSize(base_font_size * 0.9), range.clone());
            }
            builder.push(StyleProperty::Brush(brush), range);
        }

        let mut layout = builder.build(&full);
        if first_line_indent > 0.0 {
            layout.set_text_indent(first_line_indent, IndentOptions::default());
        }
        if align != Alignment::Start {
            layout.set_alignment(align, AlignmentOptions::default());
        }
        layout.break_all_lines(Some(max_width));
        (full, layout)
    }

    fn emit_layout_lines(
        &mut self,
        layout: &Layout<TextBrush>,
        full_text: &str,
        x: f32,
    ) -> Result<()> {
        for line in layout.lines() {
            self.check_cancelled()?;
            let line_h = line.metrics().line_height;
            self.ensure_space(line_h);
            let y = self.y;
            let page = self.current_page_mut();
            collect_line_ops(&line, full_text, x, y, &mut page.ops, Some(&mut page.links));
            self.y += line_h;
        }
        Ok(())
    }

    fn stamp_page_numbers(&mut self) -> Result<()> {
        let total = self.pages.len();
        let footer_size = self.font_size * 0.85;
        let footer_y = if self.margin >= footer_size * 1.6 {
            self.page_h - self.margin * 0.55 - footer_size * 0.5
        } else {
            (self.page_h - footer_size * 1.4).max(0.0)
        };

        for idx in 0..total {
            self.check_cancelled()?;
            let label = format!("{} / {total}", idx + 1);
            let (full, layout) = self.shape_plain(
                &label,
                footer_size,
                1.2,
                self.content_w,
                COLOR_MUTED,
                Alignment::Center,
            );
            if let Some(line) = layout.lines().next() {
                let x = self.content_x;
                collect_line_ops(&line, &full, x, footer_y, &mut self.pages[idx].ops, None);
            }
        }
        Ok(())
    }
}

struct PlacedCell<'r> {
    row: usize,
    col: usize,
    colspan: usize,
    rowspan: usize,
    cell: &'r IrCell,
    ops: Vec<DrawOp>,
    links: Vec<LinkOp>,
    min_height: f32,
}

fn place_table_cells(rows: &[IrRow]) -> (Vec<PlacedCell<'_>>, usize) {
    let mut occupied: Vec<usize> = Vec::new();
    let mut placed: Vec<PlacedCell<'_>> = Vec::new();
    let mut num_cols = 1usize;

    for (r_idx, row) in rows.iter().enumerate() {
        let mut col = 0usize;
        for cell in &row.cells {
            while col < occupied.len() && occupied[col] > 0 {
                col += 1;
            }
            let colspan = cell.colspan.max(1) as usize;
            let rowspan = (cell.rowspan.max(1) as usize).min(rows.len() - r_idx);
            let end_col = col + colspan;
            if occupied.len() < end_col {
                occupied.resize(end_col, 0);
            }
            for slot in &mut occupied[col..end_col] {
                *slot = rowspan;
            }
            num_cols = num_cols.max(end_col);
            placed.push(PlacedCell {
                row: r_idx,
                col,
                colspan,
                rowspan,
                cell,
                ops: Vec::new(),
                links: Vec::new(),
                min_height: 0.0,
            });
            col = end_col;
        }
        for slot in &mut occupied {
            *slot = slot.saturating_sub(1);
        }
    }

    (placed, num_cols)
}

fn resolve_row_heights_and_bands(
    placed: &[PlacedCell<'_>],
    row_count: usize,
    min_row_h: f32,
) -> (Vec<f32>, Vec<std::ops::Range<usize>>) {
    let mut row_heights = vec![min_row_h; row_count];
    for pc in placed {
        if pc.rowspan == 1 {
            row_heights[pc.row] = row_heights[pc.row].max(pc.min_height);
        }
    }
    for pc in placed {
        if pc.rowspan > 1 {
            let end = pc.row + pc.rowspan;
            let span_h: f32 = row_heights[pc.row..end].iter().sum();
            if pc.min_height > span_h {
                row_heights[end - 1] += pc.min_height - span_h;
            }
        }
    }

    let mut row_reach: Vec<usize> = (1..=row_count).collect();
    for pc in placed {
        row_reach[pc.row] = row_reach[pc.row].max(pc.row + pc.rowspan);
    }

    let mut bands = Vec::new();
    let mut r = 0;
    while r < row_count {
        let start = r;
        let mut end = row_reach[r];
        while r < end {
            end = end.max(row_reach[r]);
            r += 1;
        }
        bands.push(start..end);
    }

    (row_heights, bands)
}

fn collect_line_ops(
    line: &parley::Line<'_, TextBrush>,
    full_text: &str,
    origin_x: f32,
    line_top_y: f32,
    ops: &mut Vec<DrawOp>,
    mut links: Option<&mut Vec<LinkOp>>,
) {
    let lm = line.metrics();
    let baseline_y = line_top_y + (lm.baseline - lm.block_min_coord);
    let line_bot_y = line_top_y + lm.line_height;
    let mut cursor_x = origin_x + lm.inline_min_coord + lm.offset;

    for run in line.runs() {
        let font_size = run.font_size();
        let face_index = run.font().index;
        let synth = run.synthesis();
        let embolden = synth.embolden();
        let skew_tan = synth.skew().map_or(0.0, |deg| deg.to_radians().tan());
        let variations: VarCoords = synth
            .variation_settings()
            .map(|(tag, val)| (tag.to_bytes(), val.to_bits()))
            .collect();
        let fm = run.font_metrics();
        let link_top = (baseline_y - fm.ascent).max(line_top_y);
        let link_bot = (baseline_y + fm.descent).min(line_bot_y);
        let link_h = (link_bot - link_top).max(1.0);

        let mut active_style: Option<(u16, TextBrush)> = None;
        let mut run_start_x = cursor_x;
        let mut run_advance = 0.0_f32;
        let mut run_glyphs: Vec<KrillaGlyph> = Vec::new();
        let mut run_text = String::new();
        let mut ligature_cursor_x = cursor_x;

        let flush = |active_style: &mut Option<(u16, TextBrush)>,
                     run_start_x: f32,
                     run_advance: &mut f32,
                     run_glyphs: &mut Vec<KrillaGlyph>,
                     run_text: &mut String,
                     ops: &mut Vec<DrawOp>,
                     links: &mut Option<&mut Vec<LinkOp>>| {
            let Some((_, brush)) = active_style.take() else {
                return;
            };
            let adv = *run_advance;
            *run_advance = 0.0;
            let glyphs = std::mem::take(run_glyphs);
            let text = std::mem::take(run_text);
            if glyphs.is_empty() {
                return;
            }

            if let Some(bg) = brush.bg {
                let top = baseline_y - fm.ascent * 0.92;
                let h = (fm.ascent * 0.92 + fm.descent * 0.85).max(font_size);
                ops.push(DrawOp::Rect {
                    x: run_start_x,
                    y: top,
                    w: adv,
                    h,
                    fill: Some(bg),
                    stroke: None,
                });
            }

            ops.push(DrawOp::TextRun {
                x: run_start_x,
                baseline: baseline_y,
                font_size,
                face_index,
                variations: variations.clone(),
                synthetic_bold: brush.bold && embolden,
                skew_tan,
                color: brush.color,
                glyphs,
                text,
            });

            if brush.underline && adv > 0.0 {
                let uy = if fm.underline_offset != 0.0 {
                    baseline_y - fm.underline_offset
                } else {
                    baseline_y + fm.descent * 0.4
                };
                let uw = fm.underline_size.max(font_size * 0.055);
                ops.push(DrawOp::Line {
                    x1: run_start_x,
                    y1: uy,
                    x2: run_start_x + adv,
                    y2: uy,
                    color: brush.color,
                    width: uw,
                    dash: None,
                });
            }

            if brush.strike && adv > 0.0 {
                let sy = if fm.strikethrough_offset != 0.0 {
                    baseline_y - fm.strikethrough_offset
                } else {
                    baseline_y - fm.ascent * 0.35
                };
                let sw = fm.strikethrough_size.max(font_size * 0.055);
                ops.push(DrawOp::Line {
                    x1: run_start_x,
                    y1: sy,
                    x2: run_start_x + adv,
                    y2: sy,
                    color: brush.color,
                    width: sw,
                    dash: None,
                });
            }

            if adv > 0.0
                && let (Some(target), Some(out_links)) = (brush.link_target(), links.as_deref_mut())
            {
                out_links.push(LinkOp {
                    x: run_start_x,
                    y: link_top,
                    w: adv,
                    h: link_h,
                    target,
                });
            }
        };

        for cluster in run.visual_clusters() {
            let range = cluster.text_range();
            let piece = &full_text[range];

            // Keep ligature continuations attached before style-change flush.
            if cluster.is_ligature_continuation() {
                run_text.push_str(piece);
                let new_end = run_text.len();
                if let Some(last) = run_glyphs.last_mut() {
                    last.text_range.end = new_end;
                }
                let cont_adv = cluster.advance();
                let cont_x = ligature_cursor_x;
                ligature_cursor_x += cont_adv;
                let cont_brush = &cluster.style().brush;
                let active_same_link = active_style.as_ref().is_some_and(|(_, b)| {
                    b.diary_link_id == cont_brush.diary_link_id && b.href == cont_brush.href
                });
                if !active_same_link
                    && cont_adv > 0.0
                    && let (Some(target), Some(out_links)) =
                        (cont_brush.link_target(), links.as_deref_mut())
                {
                    out_links.push(LinkOp {
                        x: cont_x,
                        y: link_top,
                        w: cont_adv,
                        h: link_h,
                        target,
                    });
                }
                continue;
            }

            let style_idx = cluster.style_index();
            if active_style
                .as_ref()
                .is_some_and(|(idx, _)| *idx != style_idx)
            {
                flush(
                    &mut active_style,
                    run_start_x,
                    &mut run_advance,
                    &mut run_glyphs,
                    &mut run_text,
                    ops,
                    &mut links,
                );
            }
            if active_style.is_none() {
                active_style = Some((style_idx, cluster.style().brush.clone()));
                run_start_x = cursor_x;
            }

            let cluster_start_x = cursor_x;
            let local_start = run_text.len();
            let mut pushed = false;
            for g in cluster.glyphs() {
                if !pushed {
                    run_text.push_str(piece);
                    pushed = true;
                }
                let local_end = run_text.len();
                run_glyphs.push(KrillaGlyph::new(
                    GlyphId::new(g.id),
                    g.advance / font_size,
                    g.x / font_size,
                    -g.y / font_size,
                    0.0,
                    local_start..local_end,
                    None,
                ));
                run_advance += g.advance;
                cursor_x += g.advance;
            }
            ligature_cursor_x = cluster_start_x + cluster.advance();
        }

        flush(
            &mut active_style,
            run_start_x,
            &mut run_advance,
            &mut run_glyphs,
            &mut run_text,
            ops,
            &mut links,
        );
    }
}

pub(super) fn exif_orientation(bytes: &[u8]) -> u8 {
    if bytes.starts_with(&[0xFF, 0xD8]) {
        let mut pos = 2;
        while pos + 2 <= bytes.len() {
            while pos < bytes.len() && bytes[pos] == 0xFF {
                pos += 1;
            }
            if pos >= bytes.len() {
                break;
            }
            let marker = bytes[pos];
            pos += 1;
            if marker == 0xD9 || marker == 0xDA {
                break;
            }
            if marker == 0x01 || (0xD0..=0xD8).contains(&marker) {
                continue;
            }
            if pos + 2 > bytes.len() {
                break;
            }
            let len = u16::from_be_bytes([bytes[pos], bytes[pos + 1]]) as usize;
            if len < 2 || pos + len > bytes.len() {
                break;
            }
            let payload = &bytes[pos + 2..pos + len];
            if marker == 0xE1
                && let Some(tiff) = payload.strip_prefix(b"Exif\0\0")
                && let Some(ori) = parse_tiff_orientation(tiff)
            {
                return ori;
            }
            pos += len;
        }
    } else if bytes.starts_with(&[0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A]) {
        let mut pos = 8;
        while pos + 12 <= bytes.len() {
            let len =
                u32::from_be_bytes([bytes[pos], bytes[pos + 1], bytes[pos + 2], bytes[pos + 3]])
                    as usize;
            let kind = &bytes[pos + 4..pos + 8];
            let Some(data_end) = (pos + 8).checked_add(len) else {
                break;
            };
            if data_end + 4 > bytes.len() {
                break;
            }
            if kind == b"eXIf"
                && let Some(ori) = parse_tiff_orientation(&bytes[pos + 8..data_end])
            {
                return ori;
            }
            if kind == b"IEND" {
                break;
            }
            pos = data_end + 4;
        }
    }
    1
}

fn parse_tiff_orientation(tiff: &[u8]) -> Option<u8> {
    if tiff.len() < 8 {
        return None;
    }
    let le = match &tiff[..2] {
        b"II" => true,
        b"MM" => false,
        _ => return None,
    };
    let u16_at = |off: usize| -> Option<u16> {
        let s: [u8; 2] = tiff.get(off..off + 2)?.try_into().ok()?;
        Some(if le {
            u16::from_le_bytes(s)
        } else {
            u16::from_be_bytes(s)
        })
    };
    let u32_at = |off: usize| -> Option<u32> {
        let s: [u8; 4] = tiff.get(off..off + 4)?.try_into().ok()?;
        Some(if le {
            u32::from_le_bytes(s)
        } else {
            u32::from_be_bytes(s)
        })
    };
    if u16_at(2)? != 42 {
        return None;
    }
    let ifd0 = u32_at(4)? as usize;
    let count = u16_at(ifd0)? as usize;
    for i in 0..count {
        let entry = ifd0.checked_add(2)?.checked_add(i.checked_mul(12)?)?;
        if entry + 12 > tiff.len() {
            break;
        }
        if u16_at(entry)? == 0x0112 && u16_at(entry + 2)? == 3 && u32_at(entry + 4)? >= 1 {
            let val = u16_at(entry + 8)?;
            if (1..=8).contains(&val) {
                return Some(val as u8);
            }
        }
    }
    None
}

fn decode_krilla_image(bytes: Vec<u8>) -> Option<KrillaImage> {
    let data = Data::from(bytes);
    let raw = data.as_ref();
    if raw.starts_with(&[0xFF, 0xD8]) {
        KrillaImage::from_jpeg(data, true).ok()
    } else if raw.starts_with(&[0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A]) {
        KrillaImage::from_png(data, true).ok()
    } else if raw.starts_with(b"GIF87a") || raw.starts_with(b"GIF89a") {
        KrillaImage::from_gif(data, true).ok()
    } else if raw.len() >= 12 && &raw[..4] == b"RIFF" && &raw[8..12] == b"WEBP" {
        KrillaImage::from_webp(data, true).ok()
    } else {
        None
    }
}

fn span_with_text(span: &IrSpan, text: String) -> IrSpan {
    IrSpan {
        text,
        bold: span.bold,
        italic: span.italic,
        strike: span.strike,
        underline: span.underline,
        code: span.code,
        highlight: span.highlight,
        href: span.href.clone(),
        diary_link_id: span.diary_link_id.clone(),
    }
}

pub(super) fn chunk_spans(spans: &[IrSpan]) -> Vec<Vec<IrSpan>> {
    let total: usize = spans.iter().map(|s| s.text.chars().count()).sum();
    if total <= PARAGRAPH_CHUNK {
        return vec![spans.to_vec()];
    }

    let mut chunks: Vec<Vec<IrSpan>> = Vec::new();
    let mut current: Vec<IrSpan> = Vec::new();
    let mut used = 0usize;

    for span in spans {
        let chars: Vec<char> = span.text.chars().collect();
        let mut pos = 0usize;
        while pos < chars.len() {
            let rest = &chars[pos..];
            let room = PARAGRAPH_CHUNK - used;
            if rest.len() <= room {
                used += rest.len();
                current.push(span_with_text(span, rest.iter().collect()));
                break;
            }
            let cut = break_point(rest, room);
            current.push(span_with_text(span, rest[..cut].iter().collect()));
            chunks.push(std::mem::take(&mut current));
            used = 0;
            pos += cut;
        }
        if used >= PARAGRAPH_CHUNK {
            chunks.push(std::mem::take(&mut current));
            used = 0;
        }
    }
    if !current.is_empty() {
        chunks.push(current);
    }
    chunks
}

fn break_point(chars: &[char], limit: usize) -> usize {
    const PUNCT: &[char] = &[
        '。', '！', '？', '；', '，', '、', '：', '.', '!', '?', ';', ',', ' ',
    ];
    const NO_LINE_START: &[char] = &[
        '。', '！', '？', '；', '，', '、', '：', '》', '）', '】', '」', '』', '”', '’', '.', '!',
        '?', ';', ',', ')', ']', '}',
    ];
    let lower = limit.saturating_sub(limit / 4).max(1);
    for i in (lower..=limit).rev() {
        if PUNCT.contains(&chars[i - 1]) && chars.get(i).is_none_or(|c| !NO_LINE_START.contains(c))
        {
            return i;
        }
    }
    let mut cut = limit;
    while cut > lower && chars.get(cut).is_some_and(|c| NO_LINE_START.contains(c)) {
        cut -= 1;
    }
    cut
}
