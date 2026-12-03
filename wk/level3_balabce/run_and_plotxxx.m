%% run_and_plot.m —— 运行模型并出图（不依赖 Scope 窗口，安装缺件也能用）
%  用法：把本文件与 TType_3Level_Inverter_R2022b.slx 放在同一目录，直接 F5
clear; clc; close all;

mdlFile = 'TType_3Level_Inverter_R2022bxxx.slx';
if ~exist(mdlFile, 'file'), mdlFile = 'TType_3Level_Inverter.slx'; end
[~, mdl] = fileparts(mdlFile);
if ~bdIsLoaded(mdl), load_system(mdlFile); end

out = sim(mdl);
y = out.yout.signals.values; t = out.yout.time;
ua = y(:,1); ub = y(:,2); uc = y(:,3);
ia = y(:,4); ib = y(:,5); ic = y(:,6);
uab = ua - ub; ubc = ub - uc; uca = uc - ua;

idx = t >= t(end) - 1/50;                       % 末周期
fprintf('=== 末周期统计 ===\n');
fprintf('u_a : %8.1f ~ %8.1f V\n', min(ua(idx)), max(ua(idx)));
fprintf('u_ab: %8.1f ~ %8.1f V\n', min(uab(idx)), max(uab(idx)));
fprintf('i_a : %8.2f ~ %8.2f A  (RMS %.2f A)\n', min(ia(idx)), max(ia(idx)), rms(ia(idx)));
fprintf('u_a 电平: %s V\n', mat2str(unique(round(ua(idx)/5)*5)'));

f1 = figure('Name','相电压/线电压','Color','w','Position',[80 80 1000 700]);
subplot(2,1,1); plot(t*1e3, ua, t*1e3, ub, t*1e3, uc); grid on;
ylabel('u_a, u_b, u_c (V)'); title('相电压（三电平 \pm400/0 V）'); xlim([0 t(end)*1e3]);
legend('u_a','u_b','u_c','Location','eastoutside');
subplot(2,1,2); plot(t*1e3, uab, t*1e3, ubc); grid on;
ylabel('u_{ab}, u_{bc} (V)'); xlabel('t (ms)'); title('线电压（五电平 \pm800/\pm400/0 V）');
xlim([0 t(end)*1e3]); legend('u_{ab}','u_{bc}','Location','eastoutside');

f2 = figure('Name','电流与放大','Color','w','Position',[120 100 1000 700]);
subplot(2,1,1); plot(t*1e3, ia, t*1e3, ib, t*1e3, ic); grid on;
ylabel('i_a, i_b, i_c (A)'); title('负载电流'); xlim([0 t(end)*1e3]);
legend('i_a','i_b','i_c','Location','eastoutside');
subplot(2,1,2);
i1 = t >= 0.10 & t <= 0.10 + 2/4000;
plot(t(i1)*1e3, ua(i1), '-o', 'MarkerSize', 2); grid on; ylim([-450 450]);
xlabel('t (ms)'); ylabel('u_a (V)'); title('放大：2 个开关周期（f_s = 4 kHz）');

print(f1, '-dpng', '-r120', 'result_phase_line.png');
print(f2, '-dpng', '-r120', 'result_current_zoom.png');
fprintf('图片已保存: result_phase_line.png / result_current_zoom.png\n');
