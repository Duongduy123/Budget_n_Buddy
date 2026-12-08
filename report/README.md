# CO3103 final report: Budget&Buddy

`main.pdf` is the complete report. It contains the title page, Chapters 1–6, References and Appendix A.

- Chapters 1 and 2, references [1]–[11] and Appendix A have the same content as `main-ch12.pdf`. They were retyped so that the whole report builds from these files.
- The diagrams and screenshots in Chapters 1 and 2 are taken unchanged from `main-ch12-figures.pdf`, a copy of `main-ch12.pdf`. `figdefs.tex` gives the page and crop for each figure.
- The page layout follows `main-ch12.pdf`: fonts, margins, header, footer, table and caption style, and title page.

| File | Content |
|---|---|
| `main.tex` | Preamble, page layout and document order |
| `titlepage.tex` | Title page: HCMUT logo, instructor, group, class, semester and student list (copied from very_old_report.pdf) |
| `chapter1.tex` | Requirements (as in main-ch12) |
| `chapter2.tex` | System modelling and UI/UX (as in main-ch12) |
| `chapter3.tex` | Task 3: database (ER diagrams, schema), architecture, component diagram, API, deployment diagram, traceability |
| `chapter4.tex` | Task 4: Sprint 1 MVP |
| `chapter5.tex` | Task 5: Sprint 2, system testing, acceptance-criteria status, documentation, demo, Gen-AI declaration, lessons learned |
| `chapter6.tex` | Advanced tracks 6b, 6d, 6c (done) and 6a (partial) |
| `appendix.tex` | Appendix A: acceptance criteria (as in main-ch12) |
| `references.bib` | All references |
| `figdefs.tex`, `main-ch12-figures.pdf` | Figures of Chapters 1–2 |
| `hcmut_logo.png` | Logo used by the title page |
| `screenshots/` | App screenshots for Figures 2.3 and 4.1 |

## How to build

You need XeLaTeX and Biber, with the CMU fonts (`cm-unicode`). The PDF was built in Docker with the `texlive/texlive:latest-small` image, after adding `cm-unicode` with `tlmgr install cm-unicode`. From this folder:

```sh
xelatex main
biber main
xelatex main
xelatex main
```

The same files also build in Overleaf. Set the compiler to XeLaTeX in the project settings.

## Still needed from the team

- **Chapter 1, NFR11** still says alert evaluation runs daily at 23:59. The app evaluates after each change and again daily at 01:00. This text was kept the same as main-ch12. Update NFR11 (and AC-23/AC-25 wording if needed).
