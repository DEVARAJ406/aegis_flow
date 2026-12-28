# IJERT / IEEE Submission Compilation Checklist — AegisFlow

Use this checklist before submitting `AegisFlow_IJERT_Paper.tex` (or exporting to DOCX/PDF) to **IJERT (ISSN: 2278-0181)** or an IEEE conference.

---

## 1. Author & Metadata Placeholders to Fill In
- [ ] Replace `[author-email@domain.edu]` in `AegisFlow_IJERT_Paper.tex`.
- [ ] Fill in `[Co-Author Name(s)]` and `[coauthor-email@domain.edu]` (or remove the second `\IEEEauthorblockN` block if single-author).
- [ ] Confirm affiliation wording: *Department of Computer Science and Engineering, Knowledge Institute of Technology, Salem, Tamil Nadu, India*.
- [ ] Confirm journal header/footer info matches the target call (Volume/Issue/Pages assigned after acceptance).

---

## 2. Real-Device Empirical Benchmark Slots (`[Measure on Device]`)
Do **not** submit fabricated numbers. Install the release APK from GitHub Actions on a physical Android device (or multi-user cohort), run structured trials, and populate Table III in both `.tex` and `.md`:

| Metric | How to Measure | Value |
| :--- | :--- | :--- |
| Equal Error Rate (EER, Static Baseline) | Run evaluation script with adaptation disabled across owner + impostor sessions | `[Measure on Device]` |
| Equal Error Rate (EER, Zero-Drift AegisFlow) | Repeat across multi-day posture/fatigue shifts with adaptation enabled | `[Measure on Device]` |
| False Rejection Rate (FRR, Post-Drift) | Legitimate owner sessions flagged below `freezeThreshold` / total owner windows | `[Measure on Device]` |
| False Acceptance Rate (FAR, Impostor) | Impostor sessions remaining above `freezeThreshold` / total impostor windows | `[Measure on Device]` |
| Mean Inference Latency (INT8 TFLite) | Read directly from AegisFlow **Diagnostics** screen over 100 sliding windows | `[Measure on Device]` |
| Peak Runtime RAM Footprint | Read from Android Studio Profiler or `adb shell dumpsys meminfo com.aegisflow.security` | `[Measure on Device]` |
| 24-Hour Battery Drain Overhead | Read Android Settings → Battery → AegisFlow after 24 h passive monitoring | `[Measure on Device]` |
| Mean Time-to-Freeze (Snatch-and-Run) | Stopwatch / log delta from inertial spike to `EmergencyLockScreen` render | `[Measure on Device]` |

---

## 3. Figure Quality Review (Important!)
- [x] `fig1_existing_workflow.png` converted cleanly to PNG in `docs/paper/`.
- [x] `fig2_aegisflow_architecture.png` converted cleanly to PNG in `docs/paper/`.
- [ ] **Text Fix Recommended on `fig2_aegisflow_architecture.png`:** The top status pill in the generated image currently contains a small duplicated phrase (`"100% Offline On-Device (No Cloud / No DEVICE (NO CLOUD / NO INTERNET PERMISSION)"`). Clean that single text label in Canva/Figma/PowerPoint (or regenerate the image) so it reads `"100% Offline On-Device (No Cloud / No Internet Permission)"` before camera-ready submission.
- [ ] **Optional Stage Numbering Alignment:** `fig2_aegisflow_architecture.png` groups *1. Enroll & Collect* together as a visual label; the body text lists the canonical 8 stages individually (Enroll, Collect, Preprocess, Feature Extraction, TFLite Inference, Trust Score Engine, Risk-Based Action, Zero-Drift Adaptation). Consider matching stage labels 1–8 in the updated graphic for maximum reviewer clarity.
- [ ] Verify both figures remain readable at 100% zoom inside the two-column PDF (Fig. 1 single-column, Fig. 2 spanning `figure*` full width).

---

## 4. Compiling to Submission PDF (Overleaf — No Local LaTeX Needed)
1. Zip the contents of `d:\Own todoList App\aegis_flow\docs\paper\`:
   - `AegisFlow_IJERT_Paper.tex`
   - `fig1_existing_workflow.png`
   - `fig2_aegisflow_architecture.png`
2. Go to [Overleaf](https://www.overleaf.com/) → **New Project → Upload Project** → select the zip.
3. Confirm Compiler is set to **pdfLaTeX** (Menu → Compiler → `pdfLaTeX`).
4. Click **Recompile** → download the crisp double-column PDF.
5. *(For DOCX submission if required by IJERT portal)*: Open `AegisFlow_IJERT_Paper.md` via Pandoc (`pandoc AegisFlow_IJERT_Paper.md -o AegisFlow_IJERT_Paper.docx`) or paste into the official IJERT MS Word template and insert `fig1_existing_workflow.png` and `fig2_aegisflow_architecture.png`.

---

## 5. Final Academic Compliance Checks
- [ ] Plagiarism / similarity check (Turnitin / iThenticate — typically `< 15%` excluding references).
- [ ] Verify every in-text citation `[1]`–`[6]` matches the References list and bibliography formatting.
- [ ] Verify all equations (1)–(5) render cleanly without overflowing column width.
- [ ] Confirm copyright form, funding/ethics disclosure (IRB/consent for human behavioral trials if collecting real participant data), and corresponding author phone number are ready.
- [ ] Verify no fabricated experimental metrics remain anywhere in Abstract, Tables, or Conclusion.
