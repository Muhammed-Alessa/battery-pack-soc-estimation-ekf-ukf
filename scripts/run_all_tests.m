%% Run all six test scenarios (T1 to T6)
% Runs the battery SOC estimation model once per test, with the settings of
% the test table below, and saves one figure per test, the metrics table,
% the test table and a log in:
%
%   results/corrected_2026-12/
%
% The model file on disk is not changed: every setting is made in memory and
% the model is closed without saving.
%
% Metrics are computed on a common time base: the true SOC is interpolated
% at each estimator's own sample times before the error is taken.
%
% Usage: run this script from MATLAB, from any current folder.

clearvars; close all;
scriptDir = fileparts(mfilename('fullpath'));
repoRoot  = fileparts(scriptDir);
outDir    = fullfile(repoRoot, 'results', 'corrected_2026-12');
if ~isfolder(outDir), mkdir(outDir); end
logFile = fullfile(outDir, 'run_log.txt');
if isfile(logFile), delete(logFile); end
diary(logFile);

fprintf('Run started: %s\n', char(datetime('now')));
fprintf('MATLAB %s\n', version);
v = ver;
fprintf('Products: %s\n', strjoin({v.Name}, ', '));

mdl = 'battery_soc_estimation_ekf_ukf';
try
    run(fullfile(scriptDir, 'BatterySOCEstimationData.m'));
    load_system(fullfile(repoRoot, 'models', [mdl '.slx']));

    % The battery must start from initialSOC (0.5): make sure its initial
    % SOC target is applied, not the block's default of a full battery
    set_param([mdl '/Battery' newline '(Table-Based)'], 'stateOfCharge_specify', 'on');

    % The EKF and UKF MATLAB Function blocks, found by their code
    rt = sfroot;
    charts = rt.find('-isa', 'Stateflow.EMChart');
    charts = charts(arrayfun(@(c) startsWith(c.Path, [mdl '/']), charts));
    ekf = charts(arrayfun(@(c) contains(c.Script, 'ekf_soc('), charts));
    ukf = charts(arrayfun(@(c) contains(c.Script, 'ukf_soc('), charts));
    assert(numel(ekf) == 1 && numel(ukf) == 1, 'EKF or UKF block not found.');
    ekfCode = ekf.Script;
    ukfCode = ukf.Script;

    % Blocks whose settings change from test to test
    prof   = [mdl '/Current profile1'];
    pulse  = [prof '/Continuous' newline 'Pulse Generator'];
    const  = [prof '/Current value'];
    outp   = [prof '/Current'];
    noise  = [mdl '/Voltage sensor' newline 'noise'];
    bias   = [mdl '/Current bias 0.1A'];
    ccInit = [mdl '/Initial_SOC'];

    % Test table: in T5 and T6 every estimator starts from the true SOC, so
    % each disturbance is tested on its own
    tests = struct( ...
        'id',      {'T1', 'T2', 'T3', 'T4', 'T5', 'T6'}, ...
        'profile', {'constant', 'constant', 'pulse', 'pulse', 'pulse', 'pulse'}, ...
        'kfSOC0',  {0.5, 0.8, 0.5, 0.8, 0.5, 0.5}, ...
        'ccSOC0',  {0.5, 0.8, 0.5, 0.8, 0.5, 0.5}, ...
        'noise',   {false, false, false, false, true, false}, ...
        'bias',    {false, false, false, false, false, true}, ...
        'label',   {'Constant', 'Constant, wrong initial SOC', 'Pulse', ...
                    'Pulse, wrong initial SOC', 'Pulse + voltage noise', ...
                    'Pulse + current bias'}, ...
        'file',    {'T1_constant_matched_initial_soc', 'T2_constant_wrong_initial_soc', ...
                    'T3_pulse_matched_initial_soc', 'T4_pulse_wrong_initial_soc', ...
                    'T5_pulse_voltage_noise', 'T6_pulse_current_bias'});

    rows = cell(numel(tests), 10);
    for k = 1:numel(tests)
        t = tests(k);
        fprintf('\n=== %s: %s ===\n', t.id, t.label);

        % Current profile: connect the 2 A constant or the pulse generator
        ph = get_param(outp, 'PortHandles');
        ln = get_param(ph.Inport(1), 'Line');
        if ln ~= -1, delete_line(ln); end
        if strcmp(t.profile, 'constant'), src = const; else, src = pulse; end
        sph = get_param(src, 'PortHandles');
        add_line(prof, sph.Outport(1), ph.Inport(1));

        % Start SOC of the three estimators
        set_param(ccInit, 'Value', num2str(t.ccSOC0));
        ekf.Script = char(regexprep(ekfCode, 'SOC_init = [0-9.]+;', ...
            sprintf('SOC_init = %.1f;', t.kfSOC0), 'once'));
        ukf.Script = char(regexprep(ukfCode, 'SOC_init = [0-9.]+;', ...
            sprintf('SOC_init = %.1f;', t.kfSOC0), 'once'));

        % Disturbances: noise power 0 and bias 0 switch them off
        if t.noise, set_param(noise, 'Cov', '1e-2'); else, set_param(noise, 'Cov', '0'); end
        if t.bias,  set_param(bias, 'Value', '0.1');  else, set_param(bias, 'Value', '0');  end

        simOut = sim(mdl, 'ReturnWorkspaceOutputs', 'on');
        S = {simOut.get('soc_true'), simOut.get('soc_ekf'), ...
             simOut.get('soc_ukf'), simOut.get('soc_cc')};

        % True SOC, with repeated time points removed for interpolation
        [tTrue, ia] = unique(S{1}.Time);
        yTrue = squeeze(S{1}.Data); yTrue = yTrue(ia);

        rmse = zeros(1, 3); mx = zeros(1, 3); conv = NaN(1, 3);
        tt = cell(1, 3); est = cell(1, 3); err = cell(1, 3);
        for j = 1:3
            [tt{j}, ib] = unique(S{j + 1}.Time);
            e = squeeze(S{j + 1}.Data); est{j} = e(ib);
            err{j} = est{j} - interp1(tTrue, yTrue, tt{j}, 'linear', 'extrap');
            rmse(j) = sqrt(mean(err{j}.^2));
            mx(j) = max(abs(err{j}));
            idx = find(abs(err{j}) < 0.02, 1, 'first');
            if ~isempty(idx), conv(j) = tt{j}(idx); end
        end
        fprintf('True SOC: %.4f at t = 0, %.4f at the end\n', yTrue(1), yTrue(end));
        fprintf('Samples: true %d, EKF %d, UKF %d, CC %d\n', numel(tTrue), ...
            numel(tt{1}), numel(tt{2}), numel(tt{3}));
        fprintf('EKF time step: %.4g to %.4g s\n', min(diff(tt{1})), max(diff(tt{1})));
        fprintf('RMSE (%%):      EKF %.2f, UKF %.2f, CC %.2f\n', 100 * rmse);
        fprintf('Max error (%%): EKF %.2f, UKF %.2f, CC %.2f\n', 100 * mx);

        % Convergence time is reported only when the estimators start wrong
        if t.kfSOC0 ~= 0.5
            fprintf('Convergence (s): EKF %.1f, UKF %.1f\n', conv(1), conv(2));
            convOut = {conv(1), conv(2)};
        else
            convOut = {NaN, NaN};
        end
        rows(k, :) = [{t.id, t.label}, num2cell(round(100 * rmse, 2)), ...
                      num2cell(round(100 * mx, 2)), convOut];

        % Figure in the style of compute_metrics.m
        fig = figure('Visible', 'off', 'Position', [100 100 900 500]);
        subplot(2, 1, 1);
        plot(tTrue, yTrue, 'k-', 'LineWidth', 2); hold on;
        plot(tt{1}, est{1}, 'b-', 'LineWidth', 1.5);
        plot(tt{2}, est{2}, 'g-.', 'LineWidth', 1.5);
        plot(tt{3}, est{3}, 'r--', 'LineWidth', 1.5);
        xlabel('Time (s)'); ylabel('SOC');
        legend('True SOC', 'EKF', 'UKF', 'Coulomb Counting', 'Location', 'best');
        title([t.id ': SOC Estimation Comparison']); grid on;
        subplot(2, 1, 2);
        plot(tt{1}, 100 * err{1}, 'b-', 'LineWidth', 1.5); hold on;
        plot(tt{2}, 100 * err{2}, 'g-.', 'LineWidth', 1.5);
        plot(tt{3}, 100 * err{3}, 'r--', 'LineWidth', 1.5);
        xlabel('Time (s)'); ylabel('SOC Error (%)');
        legend('EKF Error', 'UKF Error', 'CC Error', 'Location', 'best');
        title([t.id ': Estimation Error']); grid on;
        exportgraphics(fig, fullfile(outDir, [t.file '.jpg']), 'Resolution', 150);
        close(fig);
    end

    % Metrics table
    M = cell2table(rows, 'VariableNames', {'Test', 'Profile', ...
        'EKF RMSE (%)', 'UKF RMSE (%)', 'CC RMSE (%)', ...
        'EKF Max Error (%)', 'UKF Max Error (%)', 'CC Max Error (%)', ...
        'EKF Convergence (s)', 'UKF Convergence (s)'});
    writetable(M, fullfile(outDir, 'metrics_summary.csv'));

    % Test table
    dist = {'None', 'Wrong initial SOC (+30%)', 'None', 'Wrong initial SOC (+30%)', ...
            'Voltage sensor noise', 'Current sensor bias (+0.1 A)'};
    profText = {'Constant 2 A', 'Constant 2 A', 'Pulse (3 A / 0 A)', ...
                'Pulse (3 A / 0 A)', 'Pulse (3 A / 0 A)', 'Pulse (3 A / 0 A)'};
    S0 = table({tests.id}', profText', repmat(initialSOC, 6, 1), [tests.kfSOC0]', ...
        [tests.ccSOC0]', dist', 'VariableNames', {'Test', 'Current profile', ...
        'Plant SOC0', 'EKF/UKF SOC0', 'CC SOC0', 'Disturbance'});
    writetable(S0, fullfile(outDir, 'test_scenarios.csv'));

    close_system(mdl, 0);
    fprintf('\nRun finished: %s\n', char(datetime('now')));
catch ME
    fprintf('\nRUN FAILED: %s\n%s\n', ME.message, ...
        getReport(ME, 'extended', 'hyperlinks', 'off'));
    if bdIsLoaded(mdl), close_system(mdl, 0); end
end
diary off;
