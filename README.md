# Battery SOC Estimation using EKF and UKF

This repository contains a MATLAB/Simulink graduation project for lithium-ion battery State of Charge (SOC) estimation using three methods:

* Coulomb Counting (CC)
* Extended Kalman Filter (EKF)
* Unscented Kalman Filter (UKF)

The project compares the accuracy and robustness of the three estimators on a single lithium-ion cell, using a first-order Thevenin equivalent circuit battery model. The model is parameterized for a Panasonic UR18650ZTA cell and tested under different current profiles, initial SOC errors, voltage sensor noise, and current sensor bias.

---

## Project Overview

State of Charge (SOC) is one of the most important internal states in a Battery Management System (BMS). It cannot be measured directly, so it must be estimated from measurable signals such as battery current and terminal voltage.

This project implements a simulation-based SOC estimation framework in MATLAB/Simulink. A battery plant model is connected to three SOC estimators running in parallel:

1. **Coulomb Counting** as the baseline method.
2. **Extended Kalman Filter** as a model-based nonlinear estimator.
3. **Unscented Kalman Filter** as a sigma-point Kalman filter estimator.

The estimators are compared using:

* Root Mean Square Error (RMSE)
* Maximum absolute SOC error
* Convergence time from wrong initial SOC

---

## Objectives

The main objectives of this project are:

* Implement a first-order Thevenin Equivalent Circuit Model (1-RC ECM) for a lithium-ion battery in MATLAB/Simulink.
* Develop EKF and UKF algorithms for battery SOC estimation.
* Compare EKF and UKF performance against the traditional Coulomb Counting method.
* Evaluate estimator robustness under initial SOC error, voltage measurement noise, and current sensor bias.

---

## Battery Model

The battery plant is based on a first-order Thevenin equivalent circuit model. The model includes:

* Open-circuit voltage lookup table, `OCV(SOC)`
* Ohmic resistance, `R0`
* One RC polarization branch, `R1-C1`
* Terminal voltage measurement
* Current measurement
* True SOC output from the Simscape battery model

The battery is implemented using the **Battery (Table-Based)** block in Simscape Electrical.

Main battery parameters are stored in:

```text
scripts/BatterySOCEstimationData.m
```

The parameter file includes:

* SOC lookup breakpoints
* Temperature lookup points
* OCV table
* R0 table
* R1 table
* Time constant table
* Cell capacity

The file also has a Kalman filter section (`Q`, `R`, `P0`, `SOC0`) kept from the MathWorks example it is based on. The project's own EKF and UKF do not use these values; their settings are written in their code (see [Estimator Settings](#estimator-settings)).

---

## Simulink Implementation

The project was implemented in MATLAB/Simulink using a physical battery plant and estimator blocks.

The EKF and UKF estimators are implemented using MATLAB Function blocks. Readable copies of the estimator code, identical to the code inside the model, are provided in:

```text
src/
```

The Coulomb Counting estimator is the **SOC Estimator (Coulomb Counting, Variable Capacity)** block from Simscape Battery.

### EKF Simulink Model

![EKF Simulink Model](docs/images/model_ekf.png)

### UKF Simulink Model

![UKF Simulink Model](docs/images/model_ukf.png)

### Coulomb Counting Simulink Model

![Coulomb Counting Simulink Model](docs/images/model_coulomb_counting.png)

---

## Estimator Settings

The EKF and UKF use the same settings, written in `src/ekf_soc.m` and `src/ukf_soc.m` and in the matching MATLAB Function blocks:

| Setting                          | Value            |
| -------------------------------- | ---------------- |
| Sample time                      | 1 s              |
| Process noise covariance, Q      | diag(1e-5, 1e-5) |
| Measurement noise covariance, R  | 0.01 V²          |
| Initial state covariance, P0     | diag(0.1, 1e-4)  |
| Initial SOC, `SOC_init`          | 0.8              |

Their OCV, R0 and R1 tables are the 20 °C (293 K) column of the battery plant's tables.

---

## Test Current Profiles

Two current profiles were used to test the estimators.

### Constant-Current Discharge

A constant discharge current of 2 A was used to test estimator behavior under a simple load condition.

![Constant Current Profile](docs/images/current_constant_2A.png)

### Pulse-Current Profile

A pulse current profile of 3 A for 10 seconds followed by 20 seconds rest was used to test estimator behavior under dynamic loading.

![Pulse Current Profile](docs/images/current_pulse_3A_10s_20s.png)

Pulse generator configuration:

```text
Amplitude: 3 A
Period: 30 s
Pulse width: 33% of period, approximately 10 s
Phase delay: 0 s
```

---

## Test Scenarios

The estimators were evaluated under six test scenarios.

| Test | Current Profile | Plant SOC₀ | EKF/UKF SOC₀ | CC SOC₀ | Disturbance                  |
| ---- | --------------- | ---------: | -----------: | ------: | ---------------------------- |
| T1   | Constant 2 A    |        0.5 |          0.5 |     0.5 | None                         |
| T2   | Constant 2 A    |        0.5 |          0.8 |     0.8 | Wrong initial SOC (+30%)     |
| T3   | Pulse 3 A / 0 A |        0.5 |          0.5 |     0.5 | None                         |
| T4   | Pulse 3 A / 0 A |        0.5 |          0.8 |     0.8 | Wrong initial SOC (+30%)     |
| T5   | Pulse 3 A / 0 A |        0.5 |          0.8 |     0.8 | Voltage sensor noise         |
| T6   | Pulse 3 A / 0 A |        0.5 |          0.8 |     0.8 | Current sensor bias (+0.1 A) |

The CSV version of this table is available at:

```text
results/tables/test_scenarios.csv
```

Disturbance settings:

* **Voltage sensor noise (T5):** a Band-Limited White Noise block adds noise to the measured terminal voltage seen by the EKF and UKF (noise power 1e-2, sample time 1 s, seed 1234), a standard deviation of about 0.1 V.
* **Current sensor bias (T6):** a constant +0.1 A is added to the measured current seen by all three estimators.

In T5 and T6, Coulomb Counting also starts from the wrong SOC (0.8), so its error in those two tests comes mostly from the start value, not from the disturbance (see [Limitations](#limitations)).

### How to Set Up Each Test

| Setting               | Where in the model                                                                       |  T1  |  T2  |  T3   |  T4   |  T5   |  T6   |
| --------------------- | ---------------------------------------------------------------------------------------- | :--: | :--: | :---: | :---: | :---: | :---: |
| Current profile       | `Current profile1` subsystem: connect `Current value` (2 A) or the pulse generator to its output | 2 A  | 2 A  | Pulse | Pulse | Pulse | Pulse |
| CC start SOC          | `Initial_SOC` block                                                                      | 0.5  | 0.8  |  0.5  |  0.8  |  0.8  |  0.8  |
| EKF and UKF start SOC | `SOC_init` in both MATLAB Function blocks                                                | 0.5  | 0.8  |  0.5  |  0.8  |  0.8  |  0.8  |
| Voltage noise         | `Voltage sensor noise` connected to `Sum1`                                               | off  | off  |  off  |  off  |  on   |  off  |
| Current bias          | `Current bias 0.1A` connected to `Sum`                                                   | off  | off  |  off  |  off  |  off  |  on   |

The model file is saved with the pulse profile, a start SOC of 0.8, and both the voltage noise and the current bias connected. Set it up as above before running a test.

---

## Results

### T1: Constant Current with Matched Initial SOC

In this test, the plant and all estimators start from the same initial SOC of 0.5.

![T1 Result](results/figures/T1_constant_matched_initial_soc.jpg)

---

### T2: Constant Current with Wrong Initial SOC

In this test, the true battery SOC starts at 0.5, while EKF, UKF, and Coulomb Counting start at 0.8.

The Kalman filter estimators correct the initial SOC error using voltage feedback. Coulomb Counting remains offset because it has no correction mechanism.

![T2 Result](results/figures/T2_constant_wrong_initial_soc.jpg)

---

### T3: Pulse Current with Matched Initial SOC

This test uses a pulse current profile with matched initial SOC.

![T3 Result](results/figures/T3_pulse_matched_initial_soc.jpg)

---

### T4: Pulse Current with Wrong Initial SOC

This test uses a pulse current profile with 30% initial SOC error.

![T4 Result](results/figures/T4_pulse_wrong_initial_soc.jpg)

---

### T5: Pulse Current with Voltage Sensor Noise

This test evaluates estimator robustness when voltage measurement noise is added.

![T5 Result](results/figures/T5_pulse_voltage_noise.jpg)

---

### T6: Pulse Current with Current Sensor Bias

This test evaluates estimator robustness when a +0.1 A current sensor bias is added.

EKF and UKF stay close to the true SOC because they correct their estimate with the terminal voltage. Coulomb Counting has no such correction, so the bias error builds up over time: by the end of the 2000 s run it adds about 2% to the 30% error it started with (32.08% maximum error, against 30.00% in T4).

![T6 Result](results/figures/T6_pulse_current_bias.jpg)

---

## Performance Summary

| Test | Profile                     | EKF RMSE (%) | UKF RMSE (%) | CC RMSE (%) | EKF Max Error (%) | UKF Max Error (%) | CC Max Error (%) | EKF Conv. (s) | UKF Conv. (s) |
| ---- | --------------------------- | -----------: | -----------: | ----------: | ----------------: | ----------------: | ---------------: | ------------: | ------------: |
| T1   | Constant                    |         0.80 |         0.74 |        0.00 |              1.30 |              1.37 |             0.01 |             - |             - |
| T2   | Constant, wrong initial SOC |         0.83 |         0.78 |       30.00 |              5.70 |              5.67 |            30.00 |           4.0 |           4.0 |
| T3   | Pulse                       |         0.46 |         0.27 |        0.03 |              0.79 |              0.55 |             0.04 |             - |             - |
| T4   | Pulse, wrong initial SOC    |         0.52 |         0.37 |       29.98 |              5.70 |              5.65 |            30.00 |           4.0 |           4.0 |
| T5   | Pulse + voltage noise       |         1.50 |         1.51 |       29.98 |              4.78 |              5.01 |            30.00 |             - |             - |
| T6   | Pulse + current bias        |         0.62 |         0.45 |       31.03 |              5.62 |              5.57 |            32.08 |           3.0 |           3.0 |

The CSV version of this table is available at:

```text
results/tables/metrics_summary.csv
```

---

## Key Findings

The simulation results show that:

* Coulomb Counting performs well only when the initial SOC is correct and there is no current sensor bias.
* Coulomb Counting cannot correct a wrong initial SOC because it is an open-loop method.
* EKF and UKF correct a wrong initial SOC using terminal voltage feedback: in T2, T4 and T6 they come within 2% of the true SOC in 3 to 4 s (see [Limitations](#limitations) for why this is fast).
* With a wrong initial SOC (T2 and T4 to T6), EKF and UKF keep the RMSE at about 1.5% or less, while Coulomb Counting stays near 30%.
* UKF gives a lower RMSE than EKF in five of the six tests; in T5 the two are equal within 0.01%.
* A +0.1 A current sensor bias makes the Coulomb Counting error grow with time, by about 2% of SOC over 2000 s in T6.

---

## Repository Structure

```text
battery-soc-estimation-ekf-ukf/
│
├── README.md
├── requirements.md
├── .gitignore
│
├── models/
│   └── battery_soc_estimation_ekf_ukf.slx
│
├── scripts/
│   ├── BatterySOCEstimationData.m
│   └── compute_metrics.m
│
├── src/
│   ├── ekf_soc.m
│   └── ukf_soc.m
│
├── docs/
│   └── images/
│       ├── model_coulomb_counting.png
│       ├── model_ekf.png
│       ├── model_ukf.png
│       ├── current_constant_2A.png
│       ├── current_pulse_3A_10s_20s.png
│       └── pulse_generator_configuration.png
│
└── results/
    ├── figures/
    │   ├── T1_constant_matched_initial_soc.jpg
    │   ├── T2_constant_wrong_initial_soc.jpg
    │   ├── T3_pulse_matched_initial_soc.jpg
    │   ├── T4_pulse_wrong_initial_soc.jpg
    │   ├── T5_pulse_voltage_noise.jpg
    │   └── T6_pulse_current_bias.jpg
    │
    └── tables/
        ├── test_scenarios.csv
        └── metrics_summary.csv
```

---

## How to Run

1. Open MATLAB.

2. Clone or download this repository.

3. Add the repository folder to the MATLAB path.

4. Run the battery parameter setup script:

```matlab
run("scripts/BatterySOCEstimationData.m")
```

5. Open the Simulink model:

```matlab
open_system("models/battery_soc_estimation_ekf_ukf.slx")
```

6. Set up the test you want to run (see [How to Set Up Each Test](#how-to-set-up-each-test)).

7. Run the simulation from Simulink.

8. After the simulation finishes, run the metrics script:

```matlab
run("scripts/compute_metrics.m")
```

The script calculates:

* EKF RMSE
* UKF RMSE
* Coulomb Counting RMSE
* Maximum absolute error
* EKF convergence time
* UKF convergence time

---

## Requirements

This project was developed using MATLAB/Simulink.

Recommended software:

* MATLAB
* Simulink
* Simscape
* Simscape Electrical
* Simscape Battery (for the Coulomb Counting estimator block)

The model was saved in MATLAB R2023b (Update 3).

---

## Notes

The battery parameter script is based on a MATLAB/Simscape battery SOC estimation example and keeps the original MathWorks copyright notice where applicable.

The EKF and UKF implementations were added as custom MATLAB Function blocks for the graduation project comparison.

---

## Limitations

* The work is simulation-based and was not validated using real experimental battery data.
* The battery plant uses a first-order Thevenin equivalent circuit model.
* Thermal effects are not deeply analyzed.
* Aging effects are only represented indirectly through disturbance and robustness testing.
* The estimator parameters are fixed and not adapted online.
* The EKF and UKF use the plant's own OCV, R0 and R1 tables, so the model mismatch is small and the results are close to best-case. Together with the tuning (a large initial covariance P0 against a small R), this is why a 30% initial SOC error is corrected within 3 to 4 s.
* In T5 and T6, Coulomb Counting starts from the wrong SOC, so those two tests do not isolate the effect of the disturbance on it. A rerun of both with a correct start is the next step.
* The initial SOC of the EKF and UKF (`SOC_init`) is set inside their code, so changing a test means editing both MATLAB Function blocks.

---

## Future Work

Possible future improvements include:

* Validate the estimators using experimental battery data.
* Add temperature-dependent SOC estimation.
* Test adaptive EKF and adaptive UKF methods.
* Add online parameter estimation for R0, R1, and C1.
* Implement the estimator on a microcontroller.
* Extend the model from a single cell to a battery pack.

---

## Authors

- Muhammed AbdulZahra Zaboun
- Ali Majeed Kadhuim

Department of Electronics and Communications Engineering  
College of Engineering  
Gilgamesh University  
Academic year: 2025–2026

---

## Keywords

Battery Management System, State of Charge, Lithium-ion Battery, Coulomb Counting, Extended Kalman Filter, Unscented Kalman Filter, MATLAB, Simulink, Simscape Electrical, Thevenin Model
