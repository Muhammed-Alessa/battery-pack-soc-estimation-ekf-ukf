%% Compute SOC Estimation Metrics (EKF + UKF + CC)
% All signals are compared at the EKF's sample times (one per second). The
% true SOC is interpolated there, because the solver also logs it at extra
% time points (for example around the pulse edges), so comparing samples by
% their index would compare different time instants.

t = unique(soc_ekf.Time);
true_soc     = on_grid(soc_true, t);
ekf_soc_data = on_grid(soc_ekf,  t);
cc_soc_data  = on_grid(soc_cc,   t);
ukf_soc_data = on_grid(soc_ukf,  t);

% RMSE
rmse_ekf = sqrt(mean((ekf_soc_data - true_soc).^2));
rmse_cc  = sqrt(mean((cc_soc_data  - true_soc).^2));
rmse_ukf = sqrt(mean((ukf_soc_data - true_soc).^2));

% Max absolute error
maxerr_ekf = max(abs(ekf_soc_data - true_soc));
maxerr_cc  = max(abs(cc_soc_data  - true_soc));
maxerr_ukf = max(abs(ukf_soc_data - true_soc));

% Convergence time
err_ekf = abs(ekf_soc_data - true_soc);
err_ukf = abs(ukf_soc_data - true_soc);
idx_ekf = find(err_ekf < 0.02, 1, 'first');
idx_ukf = find(err_ukf < 0.02, 1, 'first');
conv_ekf = NaN; if ~isempty(idx_ekf), conv_ekf = t(idx_ekf); end
conv_ukf = NaN; if ~isempty(idx_ukf), conv_ukf = t(idx_ukf); end

fprintf('\n===== SOC Estimation Metrics =====\n');
fprintf('EKF RMSE:           %.4f (%.2f%%)\n', rmse_ekf, rmse_ekf*100);
fprintf('UKF RMSE:           %.4f (%.2f%%)\n', rmse_ukf, rmse_ukf*100);
fprintf('CC  RMSE:           %.4f (%.2f%%)\n', rmse_cc,  rmse_cc*100);
fprintf('EKF Max Error:      %.4f (%.2f%%)\n', maxerr_ekf, maxerr_ekf*100);
fprintf('UKF Max Error:      %.4f (%.2f%%)\n', maxerr_ukf, maxerr_ukf*100);
fprintf('CC  Max Error:      %.4f (%.2f%%)\n', maxerr_cc,  maxerr_cc*100);
fprintf('EKF Convergence:    %.1f s\n', conv_ekf);
fprintf('UKF Convergence:    %.1f s\n', conv_ukf);
fprintf('==================================\n');

figure('Position', [100 100 900 500]);
subplot(2,1,1);
plot(t, true_soc, 'k-', 'LineWidth', 2); hold on;
plot(t, ekf_soc_data, 'b-', 'LineWidth', 1.5);
plot(t, ukf_soc_data, 'g-.', 'LineWidth', 1.5);
plot(t, cc_soc_data, 'r--', 'LineWidth', 1.5);
xlabel('Time (s)'); ylabel('SOC');
legend('True SOC', 'EKF', 'UKF', 'Coulomb Counting', 'Location', 'best');
title('SOC Estimation Comparison');
grid on;

subplot(2,1,2);
plot(t, (ekf_soc_data - true_soc)*100, 'b-',  'LineWidth', 1.5); hold on;
plot(t, (ukf_soc_data - true_soc)*100, 'g-.', 'LineWidth', 1.5);
plot(t, (cc_soc_data  - true_soc)*100, 'r--', 'LineWidth', 1.5);
xlabel('Time (s)'); ylabel('SOC Error (%)');
legend('EKF Error', 'UKF Error', 'CC Error', 'Location', 'best');
title('Estimation Error');
grid on;

%% Local function
function y = on_grid(ts, t)
% Value of timeseries ts at times t (repeated time points removed first)
[tu, ia] = unique(ts.Time);
d = squeeze(ts.Data);
y = interp1(tu, d(ia), t, 'linear', 'extrap');
end
