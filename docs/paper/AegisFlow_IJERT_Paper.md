# AegisFlow: Zero-Drift Privacy-Preserving Continuous Authentication for Mobile Devices Using On-Device Behavioral Biometrics

**Authors:** Devaraj T, RAMYA A (`vramya28112005@gmail.com`)  
**Affiliation:** Department of Computer Science and Engineering, Knowledge Institute of Technology, Salem, Tamil Nadu, India  
**Target Journal Format:** International Journal of Engineering Research & Technology (IJERT), ISSN: 2278-0181  
**Edition:** Expanded 8-Page Publication Edition (paired with `AegisFlow_IJERT_Paper_8Page.docx` & `AegisFlow_IJERT_Paper_8Page.pdf`)

---

## Abstract

Traditional point-of-entry authentication mechanisms—including Personal Identification Numbers (PINs), passwords, and one-time physiological biometrics such as fingerprint or facial recognition—verify user identity exclusively at the moment of device unlock. Once unlocked, mobile operating systems grant an implicit, unbounded trust session, exposing devices to post-unlock vulnerabilities including unauthorized physical access, shoulder surfing, session hijacking, and snatch-and-run theft. This paper presents **AegisFlow**, an offline, on-device continuous authentication framework structured around an eight-stage pipeline: Enroll, Collect, Preprocess, Feature Extraction, TensorFlow Lite (TFLite) ML Inference, Trust Score Engine, Risk-Based Action, and Zero-Drift Adaptation, reinforced with user-configurable grace-period timers, customizable freeze thresholds, emergency all-app freeze control, dual Owner/Guest modes, and optional offline BLE / Wi-Fi Direct trusted-device control.

**Keywords—** Continuous Authentication, Behavioral Biometrics, Concept Drift, Privacy-Preserving Machine Learning, TensorFlow Lite (TFLite), On-Device Inference, Trust Score Engine, Mobile Security, Zero-Drift Adaptation.

---

## I. Introduction

### 1.1 Threat Landscape Across User Segments
- **Everyday Smartphone Users:** Unlocked phones left unattended or snatched after shoulder surfing expose banking, messaging, and OTP flows within seconds.
- **Enterprise & Remote Workers:** Shared offices and transit expose SSO tokens, corporate email, and VPN sessions.
- **Security & IT Operations Teams:** Static screen timeouts (2–10 min) conflict with least-privilege assumptions without continuous passive hand-off detection.
- **Financial, Healthcare & High-Security Sectors:** High-stakes approvals and EHR records need ongoing post-unlock assurance without cloud profiling.

### 1.2 Summary of Research Contributions
1. Content-blind multimodal sensing architecture (`canRetrieveWindowContent="false"`, 0 text / 0 GPS).
2. Quantized on-device `[1,32] → [1,1]` TFLite pipeline with deterministic Isolate-backed fallback scorer.
3. Threshold-gated Zero-Drift adaptation (`τ_adapt = 85`, corroborated Owner unlock, 64-slot FIFO replay buffer, 12 immutable anchors).
4. System-level Emergency All-App Freeze Guard with `30s/1m/5m/10m`/custom grace timer, `20–70` freeze slider, Guest Mode isolation, `FLAG_SECURE`, and 2-step Owner PIN → Biometric unlock.
5. Zero-network offline BLE / Wi-Fi Direct trusted-device pairing with HMAC-SHA256 signed control packets (`STATUS_REPORT`, `CMD_FREEZE`, `CMD_PING`) and `INTERNET` removed from the manifest.

---

## II. Literature Survey

Deep technical synthesis of `[1]` Patel et al. (2016), `[2]` Frank et al. (2013), `[3]` Teh et al. (2013), `[4]` Abuhamad et al. (2020), `[5]` Gama et al. (2014), and `[6]` David et al. (2021) — see **Table II** below for the comparative matrix.

### Table II. Comparative Literature Survey Matrix

| Study / System | Primary Modality | Execution Mode | Concept Drift Handling | Poisoning Resistance | Content Privacy |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Patel et al. (2016) `[1]` | Multi-modal survey | Conceptual | Open challenge | Not specified | Highlights camera risk |
| Frank et al. (2013) `[2]` | Touch kinematics | Offline batch eval | Static model | N/A (static) | Non-semantic geometry |
| Teh et al. (2013) `[3]` | Keystroke timing | Survey | Notes fatigue drift | Not specified | Timing-only capable |
| Abuhamad et al. (2020) `[4]` | IMU sensors | Survey (cloud/edge) | Notes mobility drift | Flags adversarial gap | Warns vs. cloud traces |
| Gama et al. (2014) `[5]` | General streams | Algorithmic | Drift taxonomy & windows | Assumes benign stream | Domain-agnostic |
| David et al. (2021) `[6]` | TinyML runtime | 100% on-device | Static flatbuffer | Out of scope | Local execution |
| **AegisFlow (Proposed)** | **Keystroke + Touch + IMU (32-dim)** | **100% offline Android** | **τ_adapt-gated FIFO + idle cal** | **Anchors + unlock corroboration** | **0 text / 0 GPS** |

---

## III. Existing System & IV. Problems of the Current System

![Fig. 1. Existing Point-of-Entry Mobile Authentication Workflow](fig1_existing_workflow.png)

Six structural flaws: (1) unbounded post-unlock OS trust after Keyguard dismissal, (2) shoulder-surfing-to-snatch attack chain, (3) cloud RTT latency & telemetry breach surface, (4) static model FRR degradation under concept drift, (5) adversarial poisoning in naive online retraining, and (6) binary lock states lacking grace timers, Guest Mode, or emergency-preserving all-app freeze.

---

## V. Proposed System

- **5.1 Core Design Pillars:** Continuous Verification, Strict Privacy-by-Design, Zero-Drift Adaptation, Offline Resilience.
- **5.2 Twelve-Screen Operational Workflow:** Welcome, Registration & Permission Rationale, Owner PIN, Guest PIN, Learning Setup, Learning Dashboard, Active Security Dashboard, Emergency Freeze Lock, Dual-Verification Hub (Owner 2-step PIN → Biometric + timed Guest), Profile/Privacy/Timing Settings, Global Learning/Active Mode Switch, and Zero-Drift Diagnostics Monitor.

---

## VI. Methodology

![Fig. 2. Proposed AegisFlow Eight-Stage On-Device Architecture](fig2_aegisflow_architecture.png)

### Table I. Non-Semantic Modalities & Privacy Guarantees

| Modality | Numerical Signals | Privacy Guarantee |
| :--- | :--- | :--- |
| Keystroke Dynamics | Dwell, flight, digram intervals, pressure | Character codes & text discarded at OS boundary |
| Touch Kinematics | Coords, curvature, area, velocity, accel, jerk, momentum | UI labels, text fields & screen buffers never read |
| Inertial Sensors (IMU) | Tri-axial accel, gyro, orientation (25–50 Hz) | Raw GPS, audio & video excluded |

### Table III. Complete 32-Dimensional Feature Extraction Schema (`0..31`)
- **`[0..7]` Keystroke Dynamics:** `dwellMean`, `dwellStd`, `dwellIQR`, `flightMean`, `flightStd`, `dwellDigramRatio`, `pressureMean`, `rhythmicRatio`
- **`[8..19]` Touch Kinematics:** `velMean`, `velMax`, `velStd`, `accelAbsMean`, `jerkMax`, `curvatureMean`, `straightnessMean`, `contactMajorMean`, `contactMinorMean`, `contactAreaIQR`, `scrollMomentumMean`, `durationMedian`
- **`[20..31]` Inertial Sensors (IMU):** `accMagMean`, `accMagStd`, `accMagSkewness`, `gyrMagMean`, `gyrMagStd`, `pitchMean`, `rollMean`, `pitchStd`, `rollStd`, `tremorEnergy`, `gripStabilityIndex`, `snatchImpulseDelta`

### Equations & Algorithm 1
- **Eq. (1):** $z_{t,i} = \mathrm{clip}((x_{t,i} - \mu_i)/\max(\sigma_i,\epsilon), -6, 6)$
- **Eq. (2):** $T_t = \mathrm{clip}((1-\alpha_t)T_{t-1} + \alpha_t(100 s_t), 0, 100)$ ($\alpha_{\text{drop}}=0.58$, $\alpha_{\text{norm}}=0.24$)
- **Eq. (3):** $(T_t < \theta_{\text{freeze}} \land t - t_{\text{breach}} \ge G) \lor \text{SnatchSpike}_t \lor \text{CMD\_FREEZE}_{\text{valid}}$
- **Eq. (4):** $(T_t \ge \tau_{\text{adapt}}) \land \text{CorroboratedUnlock}_t \land \neg\text{GuestMode}_t$ ($\tau_{\text{adapt}}=85$, $|\mathcal{B}|\le 64$, $|\mathcal{A}|=12$)
- **Eq. (5):** $\sigma = \mathrm{HMAC\text{-}SHA256}(K, \text{type}\|\text{senderId}\|\text{ts}\|\text{nonce}\|\text{payload})$

*(See `AegisFlow_IJERT_Paper_8Page.docx` / `.pdf` / `.tex` for full boxed `Algorithm 1` listing.)*

---

## VII. Results, Evaluation Protocol & Discussion

- **Table IV:** Cloud-Based vs. Proposed AegisFlow Operational Comparison.
- **Table V:** Automated Software Verification Suite — **15 / 15 Passing** (`test/pipeline_test.dart` & `test/peer_link_test.dart`).
- **Table VI:** Attack Vector & Mitigation Matrix (6 threats: unattended access, shoulder-surfing/snatch, adversarial poisoning, replay/mimicry, spoofed peer `CMD_FREEZE`, network privacy inference).
- **Table VII:** Empirical Benchmark Template — all physical Android metrics clearly marked **`[Measure on Device]`**.
- **Section 7.5:** Usability vs. Security Trade-Offs.

---

## VIII. Conclusion, Limitations & Future Work

Summarizes AegisFlow's offline eight-stage pipeline, documents explicit limitations (cold-start baseline, rooted-OS boundary, pending real-device longitudinal trials), and outlines future work (`flutter_litert` + TEE attestation, meta-learned cold-start encoders, encrypted cross-device calibration).

---

## References

[1] V. M. Patel et al., *IEEE Signal Processing Magazine*, vol. 33, no. 4, pp. 49–61, 2016.  
[2] M. Frank et al., *IEEE Trans. Inf. Forensics Security*, vol. 8, no. 1, pp. 136–148, 2013.  
[3] P. S. Teh, A. B. J. Teoh, and S. Yue, *The Scientific World Journal*, Art. no. 408280, 2013.  
[4] M. Abuhamad et al., *IEEE Internet Things J.*, vol. 8, no. 1, pp. 65–84, 2020.  
[5] J. Gama et al., *ACM Computing Surveys*, vol. 46, no. 4, pp. 1–37, 2014.  
[6] R. David et al., *Proc. MLSys*, vol. 3, pp. 800–811, 2021.
