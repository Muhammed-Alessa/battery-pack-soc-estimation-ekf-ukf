# Requirements

This project was developed using MATLAB/Simulink for battery State of Charge (SOC) estimation with Coulomb Counting, Extended Kalman Filter (EKF), and Unscented Kalman Filter (UKF).

## Required Software

The following software is required to run the Simulink model and MATLAB scripts:

- MATLAB
- Simulink
- Simscape
- Simscape Electrical
- Simscape Battery (the Coulomb Counting estimator is its SOC Estimator (Coulomb Counting, Variable Capacity) block)

## Recommended MATLAB Version

The model was saved in MATLAB R2023b (Update 3). The SOC Estimator (Coulomb Counting, Variable Capacity) block it uses is available in Simscape Battery from R2023a.

Recommended version:

```text
MATLAB R2023b or newer
```

## Required MATLAB Products

The main required MATLAB products are:

```text
MATLAB
Simulink
Simscape
Simscape Electrical
Simscape Battery
```

## Optional MATLAB Products

The following products may be useful, but are not strictly required for the basic project workflow:

```text
Control System Toolbox
Signal Processing Toolbox
MATLAB Coder
Embedded Coder
```

Notes:

- Control System Toolbox can be useful for control and estimation analysis.
- MATLAB Coder and Embedded Coder are useful only if the estimator is later prepared for embedded implementation.

## Project Files Needed to Run

Make sure the following files and folders exist in the repository:

```text
models/battery_soc_estimation_ekf_ukf.slx
scripts/BatterySOCEstimationData.m
scripts/compute_metrics.m
scripts/run_all_tests.m
scripts/check_plant_variants.m
src/ekf_soc.m
src/ukf_soc.m
```

## How to Run the Project

1. Open MATLAB.

2. Clone or download this repository.

3. In MATLAB, go to the repository folder and add it to the MATLAB path with its subfolders (the model loads `scripts/BatterySOCEstimationData.m` when it opens):

```matlab
addpath(genpath(pwd))
```

4. Run the battery parameter setup script:

```matlab
run("scripts/BatterySOCEstimationData.m")
```

5. Open the Simulink model:

```matlab
open_system("models/battery_soc_estimation_ekf_ukf.slx")
```

6. Set up the test you want to run (see "How to Set Up Each Test" in the README).

7. Run the simulation from Simulink.

8. After the simulation finishes, run the metrics script:

```matlab
run("scripts/compute_metrics.m")
```

To run all six tests at once instead, run:

```matlab
run("scripts/run_all_tests.m")
```

It sets up each test in memory, writes the figures and tables to `results/corrected_2026-12/`, and leaves the model file unchanged.

To rerun the check of the battery-plant settings and the filter tuning (see "Where the EKF and UKF Errors Come From" in the README):

```matlab
run("scripts/check_plant_variants.m")
```

## Expected Outputs

After running the simulation and metrics script, the project should produce:

- SOC comparison plots
- SOC estimation error plots
- RMSE values
- Maximum absolute SOC error values
- EKF and UKF convergence time values

The expected output signals from Simulink are:

```text
soc_true
soc_ekf
soc_ukf
soc_cc
```

The `compute_metrics.m` script uses these signals to calculate the final performance metrics.

## Operating System

The project was prepared on Windows, but it should also work on other operating systems supported by MATLAB and Simulink.

Recommended operating system:

```text
Windows 10 or Windows 11
```

## Hardware Requirements

No special hardware is required because this is a simulation-based project.

Recommended minimum computer specifications:

```text
8 GB RAM
Modern multi-core CPU
At least 2 GB free disk space
```

A stronger computer is recommended for smoother Simulink and Simscape simulation performance.

## Notes

- This is a simulation-only project.
- No physical battery hardware is required.
- No external dataset is required for the basic simulation.
- The EKF and UKF estimators are implemented inside MATLAB Function blocks in the Simulink model.
- Readable copies of the EKF and UKF code are provided in `src/`.
- The battery parameter script should be run before starting the simulation.

## Troubleshooting

If the Simulink model does not run, check the following:

1. Make sure Simscape, Simscape Electrical and Simscape Battery are installed.
2. Make sure `BatterySOCEstimationData.m` was run before the simulation.
3. Make sure the repository folder and its subfolders are on the MATLAB path.
4. Make sure the output signal names match the names used in `compute_metrics.m`.
5. Make sure the Simulink model file path matches the path written in the README.

