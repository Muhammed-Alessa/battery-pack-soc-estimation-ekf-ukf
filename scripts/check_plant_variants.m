%% Check: where the EKF and UKF errors come from
% Reruns the tests with different battery-plant settings and filter tuning:
% A: plant as configured (Simulation temperature 25 degC, cycle fade on)
% B: plant matched to the estimators (20 degC, fade off)
% C: 20 degC, fade on        D: 25 degC, fade off
% E: as B, with process noise Q = diag(1e-10, 1e-10) in both filters
% F: as A, with process noise Q = diag(1e-10, 1e-10) in both filters
% Writes results/check_plant_variants/metrics.csv and run_log.txt.
% The model file is not changed: settings are made in memory and the model
% is closed without saving.

clearvars; close all;
scriptDir = fileparts(mfilename('fullpath'));
repoRoot  = fileparts(scriptDir);
outDir    = fullfile(repoRoot, 'results', 'check_plant_variants');
if ~isfolder(outDir), mkdir(outDir); end
logFile = fullfile(outDir, 'run_log.txt');
if isfile(logFile), delete(logFile); end
diary(logFile);
fprintf('Run started: %s\n', char(datetime('now')));
warning('off', 'Simulink:Engine:OutputNotConnected');

mdl = 'battery_soc_estimation_ekf_ukf';
try
    run(fullfile(scriptDir, 'BatterySOCEstimationData.m'));
    load_system(fullfile(repoRoot, 'models', [mdl '.slx']));
    bat = [mdl '/Battery' newline '(Table-Based)'];
    set_param(bat, 'stateOfCharge_specify', 'on');
    T0    = get_param(bat, 'temperature');
    dV0_0 = get_param(bat, 'dV0vec');
    dAH_0 = get_param(bat, 'dAHvec');
    fprintf('Battery: temperature = %s %s, thermal port = %s, fade = %s\n', T0, ...
        get_param(bat, 'temperature_unit'), get_param(bat, 'thermal_port'), get_param(bat, 'prm_fade'));

    rt = sfroot;
    charts = rt.find('-isa', 'Stateflow.EMChart');
    charts = charts(arrayfun(@(c) startsWith(c.Path, [mdl '/']), charts));
    ekf = charts(arrayfun(@(c) contains(c.Script, 'ekf_soc('), charts));
    ukf = charts(arrayfun(@(c) contains(c.Script, 'ukf_soc('), charts));
    assert(numel(ekf) == 1 && numel(ukf) == 1, 'EKF or UKF block not found.');
    ekfCode = ekf.Script;
    ukfCode = ukf.Script;

    prof   = [mdl '/Current profile1'];
    pulse  = [prof '/Continuous' newline 'Pulse Generator'];
    const  = [prof '/Current value'];
    outp   = [prof '/Current'];
    noise  = [mdl '/Voltage sensor' newline 'noise'];
    bias   = [mdl '/Current bias 0.1A'];
    ccInit = [mdl '/Initial_SOC'];

    tests = struct( ...
        'id',      {'T1', 'T2', 'T3', 'T4', 'T5', 'T6'}, ...
        'profile', {'constant', 'constant', 'pulse', 'pulse', 'pulse', 'pulse'}, ...
        'kfSOC0',  {0.5, 0.8, 0.5, 0.8, 0.5, 0.5}, ...
        'ccSOC0',  {0.5, 0.8, 0.5, 0.8, 0.5, 0.5}, ...
        'noise',   {false, false, false, false, true, false}, ...
        'bias',    {false, false, false, false, false, true});

    variants = struct( ...
        'name',   {'A 25C fade on', 'B 20C fade off', 'C 20C fade on', 'D 25C fade off', ...
                   'E 20C fade off Q 1e-10', 'F 25C fade on Q 1e-10'}, ...
        'temp',   {T0, '293.15', '293.15', T0, '293.15', T0}, ...
        'fade',   {true, false, true, false, false, true}, ...
        'smallQ', {false, false, false, false, true, true}, ...
        'tests',  {1:6, 1:6, [1 3], [1 3], [1 3], [1 3]});

    rows = cell(0, 11);
    for v = 1:numel(variants)
        V = variants(v);
        set_param(bat, 'temperature', V.temp);
        if V.fade
            set_param(bat, 'dV0vec', dV0_0, 'dAHvec', dAH_0);
        else
            set_param(bat, 'dV0vec', 'zeros(1, 84)', 'dAHvec', 'zeros(1, 84)');
        end
        ekfBase = ekfCode;
        ukfBase = ukfCode;
        if V.smallQ
            qOld = 'Q_cov = diag\(\[1e-5, 1e-5\]\);';
            qNew = 'Q_cov = diag([1e-10, 1e-10]);';
            ekfBase = char(regexprep(ekfCode, qOld, qNew, 'once'));
            ukfBase = char(regexprep(ukfCode, qOld, qNew, 'once'));
            assert(contains(ekfBase, '1e-10') && contains(ukfBase, '1e-10'), 'Q line not found.');
        end
        for k = V.tests
            t = tests(k);
            ph = get_param(outp, 'PortHandles');
            ln = get_param(ph.Inport(1), 'Line');
            if ln ~= -1, delete_line(ln); end
            if strcmp(t.profile, 'constant'), src = const; else, src = pulse; end
            sph = get_param(src, 'PortHandles');
            add_line(prof, sph.Outport(1), ph.Inport(1));
            set_param(ccInit, 'Value', num2str(t.ccSOC0));
            ekf.Script = char(regexprep(ekfBase, 'SOC_init = [0-9.]+;', ...
                sprintf('SOC_init = %.1f;', t.kfSOC0), 'once'));
            ukf.Script = char(regexprep(ukfBase, 'SOC_init = [0-9.]+;', ...
                sprintf('SOC_init = %.1f;', t.kfSOC0), 'once'));
            if t.noise, set_param(noise, 'Cov', '1e-2'); else, set_param(noise, 'Cov', '0'); end
            if t.bias,  set_param(bias, 'Value', '0.1');  else, set_param(bias, 'Value', '0');  end

            simOut = sim(mdl, 'ReturnWorkspaceOutputs', 'on');
            S = {simOut.get('soc_true'), simOut.get('soc_ekf'), ...
                 simOut.get('soc_ukf'), simOut.get('soc_cc')};
            [tTrue, ia] = unique(S{1}.Time);
            yTrue = squeeze(S{1}.Data); yTrue = yTrue(ia);
            rmse = zeros(1, 3); mx = zeros(1, 3); conv = NaN(1, 3);
            for j = 1:3
                [tt, ib] = unique(S{j + 1}.Time);
                e = squeeze(S{j + 1}.Data); e = e(ib);
                err = e - interp1(tTrue, yTrue, tt, 'linear', 'extrap');
                rmse(j) = sqrt(mean(err.^2));
                mx(j) = max(abs(err));
                idx = find(abs(err) < 0.02, 1, 'first');
                if ~isempty(idx), conv(j) = tt(idx); end
            end
            if t.kfSOC0 == 0.5, conv(:) = NaN; end
            fprintf('%s | %s: RMSE EKF %.2f UKF %.2f CC %.2f | max EKF %.2f UKF %.2f CC %.2f | true SOC %.4f to %.4f\n', ...
                V.name, t.id, 100 * rmse, 100 * mx, yTrue(1), yTrue(end));
            rows(end + 1, :) = {V.name, t.id, round(100 * rmse(1), 2), round(100 * rmse(2), 2), ...
                round(100 * rmse(3), 2), round(100 * mx(1), 2), round(100 * mx(2), 2), ...
                round(100 * mx(3), 2), conv(1), conv(2), round(yTrue(end), 4)}; %#ok<AGROW>
        end
    end
    M = cell2table(rows, 'VariableNames', {'Variant', 'Test', 'EKF RMSE (%)', 'UKF RMSE (%)', ...
        'CC RMSE (%)', 'EKF Max (%)', 'UKF Max (%)', 'CC Max (%)', 'EKF Conv (s)', ...
        'UKF Conv (s)', 'True SOC end'});
    writetable(M, fullfile(outDir, 'metrics.csv'));
    close_system(mdl, 0);
    fprintf('\nRun finished: %s\n', char(datetime('now')));
catch ME
    fprintf('\nRUN FAILED: %s\n%s\n', ME.message, getReport(ME, 'extended', 'hyperlinks', 'off'));
    if bdIsLoaded(mdl), close_system(mdl, 0); end
end
warning('on', 'Simulink:Engine:OutputNotConnected');
diary off;
