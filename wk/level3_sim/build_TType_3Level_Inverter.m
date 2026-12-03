function build_TType_3Level_Inverter
%% ========================================================================
%  T 型三电平（T-NPC）三相逆变器 —— Simulink 模型自动生成脚本
%  适用版本：MATLAB / Simulink R2022b 及以上
%  依赖工具箱：Simulink + Simscape Electrical (Specialized Power Systems)
%
%  用法：命令窗口执行  build_TType_3Level_Inverter
%        当前目录生成 TType_3Level_Inverter.slx
%
%  主电路：Vdc 经 C1/C2 分压得中点 N（零电平），中点接地
%          每相：S1(P→A)、S4(A→N-)，S2/S3 共射极反串联钳位(A↔N)
%                每个开关反并联二极管（T 型桥臂零电平必需的双向通路）
%  调制  ：载波层叠 LS-PWM（双层三角载波），相电压 3 电平、线电压 5 电平
% ========================================================================

mdl = 'TType_3Level_Inverter';

%% 1. 设计参数 -----------------------------------------------------------
P.Vdc  = 800;        % 直流母线电压 (V)
P.Cdc  = 4700e-6;    % 直流分压电容 (F)
P.Vc0  = P.Vdc/2;    % 电容初始电压 (V)
P.f1   = 50;         % 基波频率 (Hz)
P.fs   = 4000;       % 载波频率 (Hz)
P.m    = 0.9;        % 调制度
P.R    = 10;         % 负载电阻 (ohm/相)
P.L    = 2e-3;       % 负载电感 (H/相)
P.Ts   = 5e-6;       % 仿真步长 (s)
P.Tsim = 0.12;       % 仿真时长 (s)
P.knp  = 3e-3;       % 中点电位平衡比例系数 (1/V)

%% 2. 新建模型 -----------------------------------------------------------
if bdIsLoaded(mdl), close_system(mdl, 0); end
if exist([mdl '.slx'], 'file'), delete([mdl '.slx']); end
new_system(mdl); load_system(mdl);

mw = get_param(mdl, 'ModelWorkspace');
mw.assignin('Vdc', P.Vdc); mw.assignin('Cdc', P.Cdc); mw.assignin('Vc0', P.Vc0);
mw.assignin('f1',  P.f1);  mw.assignin('fs',  P.fs);  mw.assignin('m',   P.m);
mw.assignin('R',   P.R);   mw.assignin('L',   P.L);   mw.assignin('Ts',  P.Ts);
mw.assignin('Tsim', P.Tsim);
mw.assignin('knp',  P.knp);

set_param(mdl, 'StopTime', num2str(P.Tsim), 'SolverType', 'Fixed-step', ...
               'Solver', 'FixedStepDiscrete', 'FixedStep', num2str(P.Ts), 'StartTime', '0');

%% 3. 布局常数 -----------------------------------------------------------
X      = [780 1120 1460];    % 三相桥臂中线 x
yP     = 60;                 % 正母线
yS1e   = 190;                % S1 发射极（节点 A 上端）
yS4c   = 700;                % S4 集电极（节点 A 下端）
yN     = 830;                % 负母线
yLoad  = [210 320 460];      % 三相输出（负载）引出高度
yClamp = [240 370 500];      % 钳位支路高度
xVM    = 1520;               % 相电压表 x
xCM    = 1750;               % 电流表 x
xLoad  = 1880;               % 负载 x
phName = {'a','b','c'};

%% 4. 直流侧 -------------------------------------------------------------
add_block('powerlib/powergui', [mdl '/powergui'], 'Position', [40 20 110 70]);
set_param([mdl '/powergui'], 'SimulationMode', 'Discrete', 'Ts', 'Ts');

add_block('powerlib/Electrical Sources/DC Voltage Source', [mdl '/Vdc'], ...
          'Position', [120 180 180 300], 'Orientation', 'down', 'Amplitude', 'Vdc');
shift_port([mdl '/Vdc'], 'RConn', 1, [150 180]);      % 正极朝上

add_block('powerlib/Elements/Series RLC Branch', [mdl '/Rs'], ...
          'Position', [250 40 310 80], 'BranchType', 'R', 'Resistance', '1e-3');
shift_port([mdl '/Rs'], 'LConn', 1, [250 yP]);

add_block('powerlib/Elements/Series RLC Branch', [mdl '/C1'], ...
          'Position', [360 90 400 230], 'Orientation', 'down');
set_param([mdl '/C1'], 'BranchType', 'C', 'Capacitance', 'Cdc', ...
                       'Setx0', 'on', 'InitialVoltage', 'Vc0');
shift_port([mdl '/C1'], 'LConn', 1, [380 yP]);

add_block('powerlib/Elements/Series RLC Branch', [mdl '/C2'], ...
          'Position', [360 660 400 830], 'Orientation', 'down');
set_param([mdl '/C2'], 'BranchType', 'C', 'Capacitance', 'Cdc', ...
                       'Setx0', 'on', 'InitialVoltage', 'Vc0');
shift_port([mdl '/C2'], 'RConn', 1, [380 yN]);

add_block('powerlib/Elements/Ground', [mdl '/GND_N'], 'Position', [300 415 330 445]);
shift_port([mdl '/GND_N'], 'LConn', 1, [380 445]);

% 电容电压测量（中点电位闭环平衡用）
add_block('powerlib/Measurements/Voltage Measurement', [mdl '/Vm_C1'], 'Position', [430 95 510 135]);
add_block('powerlib/Measurements/Voltage Measurement', [mdl '/Vm_C2'], 'Position', [430 700 510 740]);
add_block('simulink/Signal Routing/Goto', [mdl '/GVc1'], 'Position', [540 100 600 118], ...
          'GotoTag', 'Vc1', 'TagVisibility', 'global');
add_block('simulink/Signal Routing/Goto', [mdl '/GVc2'], 'Position', [540 705 600 723], ...
          'GotoTag', 'Vc2', 'TagVisibility', 'global');

%% 5. 三相桥臂（含反并联二极管）-----------------------------------------
for p = 1:3
    x = X(p); s = phName{p}; yc = yClamp(p);

    % --- S1: P -> A ---
    add_block('powerlib/Power Electronics/IGBT', sprintf('%s/S1%s', mdl, s), ...
              'Position', [x-35 yP x+35 yS1e], 'Orientation', 'down');
    shift_port(sprintf('%s/S1%s', mdl, s), 'LConn', 1, [x yP]);
    add_block('powerlib/Power Electronics/Diode', sprintf('%s/D1%s', mdl, s), ...
              'Position', [x+30 yP x+70 yS1e], 'Orientation', 'up');
    % --- S4: A -> N- ---
    add_block('powerlib/Power Electronics/IGBT', sprintf('%s/S4%s', mdl, s), ...
              'Position', [x-35 yS4c x+35 yN], 'Orientation', 'down');
    shift_port(sprintf('%s/S4%s', mdl, s), 'LConn', 1, [x yS4c]);
    add_block('powerlib/Power Electronics/Diode', sprintf('%s/D4%s', mdl, s), ...
              'Position', [x+30 yS4c x+70 yN], 'Orientation', 'up');
    % --- S3: N -> M（集电极在左、发射极在右）---
    add_block('powerlib/Power Electronics/IGBT', sprintf('%s/S3%s', mdl, s), ...
              'Position', [x-285 yc-25 x-165 yc+25]);
    add_block('powerlib/Power Electronics/Diode', sprintf('%s/D3%s', mdl, s), ...
              'Position', [x-285 yc+40 x-165 yc+64], 'Orientation', 'left');
    % --- S2: A -> M（集电极在右、发射极在左）---
    add_block('powerlib/Power Electronics/IGBT', sprintf('%s/S2%s', mdl, s), ...
              'Position', [x-140 yc-25 x-20 yc+25], 'Orientation', 'left');
    shift_port(sprintf('%s/S2%s', mdl, s), 'RConn', 1, [x-140 yc]);
    add_block('powerlib/Power Electronics/Diode', sprintf('%s/D2%s', mdl, s), ...
              'Position', [x-140 yc+40 x-20 yc+64]);
end

%% 6. 负载与电压/电流测量 -------------------------------------------------
for p = 1:3
    s = phName{p}; yl = yLoad(p);
    add_block('powerlib/Measurements/Current Measurement', sprintf('%s/i_%s', mdl, s), ...
              'Position', [xCM yl-20 xCM+40 yl+20]);
    shift_port(sprintf('%s/i_%s', mdl, s), 'LConn', 1, [xCM yl]);
    add_block('powerlib/Elements/Series RLC Branch', sprintf('%s/Load_%s', mdl, s), ...
              'Position', [xLoad yl-25 xLoad+80 yl+25]);
    set_param(sprintf('%s/Load_%s', mdl, s), 'BranchType', 'RL', ...
              'Resistance', 'R', 'Inductance', 'L');
    shift_port(sprintf('%s/Load_%s', mdl, s), 'LConn', 1, [xLoad yl]);

    add_block('powerlib/Measurements/Voltage Measurement', sprintf('%s/u_%s', mdl, s), ...
              'Position', [xVM yl+8 xVM+80 yl+48]);
    shift_port(sprintf('%s/u_%s', mdl, s), 'LConn', 1, [xVM yl+18]);
    p2 = port_pos(sprintf('%s/u_%s', mdl, s), 'LConn', 2);
    add_block('powerlib/Elements/Ground', sprintf('%s/GND_%s', mdl, s), ...
              'Position', [p2(1)-15 p2(2)+15 p2(1)+15 p2(2)+45]);
    shift_port(sprintf('%s/GND_%s', mdl, s), 'LConn', 1, [p2(1) p2(2)+40]);
end

%% 7. 控制器 -------------------------------------------------------------
add_block('built-in/Subsystem', [mdl '/Controller'], 'Position', [620 900 780 1180]);
for nm = {'In1','Out1'}
    if getSimulinkBlockHandle([mdl '/Controller/' nm{1}]) > 0
        delete_block([mdl '/Controller/' nm{1}]);
    end
end
C = [mdl '/Controller'];

add_block('simulink/Sources/Repeating Sequence', [C '/Carr_up'], 'Position', [110 50 170 90]);
set_param([C '/Carr_up'], 'rep_seq_t', '[0  1/(2*fs)  1/fs]', 'rep_seq_y', '[0  1  0]');
add_block('simulink/Sources/Repeating Sequence', [C '/Carr_dn'], 'Position', [110 140 170 180]);
set_param([C '/Carr_dn'], 'rep_seq_t', '[0  1/(2*fs)  1/fs]', 'rep_seq_y', '[-1  0  -1]');

phDeg = [0 -120 120];
for p = 1:3
    s = phName{p}; yb = 240 + 85*(p-1);
    add_block('simulink/Sources/Sine Wave', [C '/Ref_' s], 'Position', [110 yb 170 yb+40]);
    set_param([C '/Ref_' s], 'Amplitude', 'm', 'Bias', '0', 'Frequency', '2*pi*f1', ...
              'Phase', sprintf('%g*pi/180', phDeg(p)));
    add_block('simulink/Logic and Bit Operations/Relational Operator', [C '/P_' s], ...
              'Position', [240 yb-5 280 yb+15], 'Operator', '>');
    add_block('simulink/Logic and Bit Operations/Relational Operator', [C '/N_' s], ...
              'Position', [240 yb+45 280 yb+65], 'Operator', '<');
    add_block('simulink/Logic and Bit Operations/Logical Operator', [C '/OR_' s], ...
              'Position', [330 yb+18 360 yb+38], 'Operator', 'OR');
    add_block('simulink/Logic and Bit Operations/Logical Operator', [C '/O_' s], ...
              'Position', [410 yb+18 440 yb+38], 'Operator', 'NOT');
    % 中点平衡：共模直流注入（Δu 叠加到三相参考，线电压不受影响）
    add_block('simulink/Math Operations/Sum', [C '/SumRef_' s], ...
              'Position', [195 yb-2 220 yb+42], 'Inputs', '++', 'IconShape', 'rectangular');
    add_block('simulink/Signal Routing/From', [C '/FNP_' s], ...
              'Position', [118 yb-50 165 yb-32], 'GotoTag', 'NPoff');
end
% 中点偏差 -> 共模偏置
add_block('simulink/Signal Routing/From', [C '/FromVc1'], 'Position', [350 60 390 78], 'GotoTag', 'Vc1');
add_block('simulink/Signal Routing/From', [C '/FromVc2'], 'Position', [350 95 390 113], 'GotoTag', 'Vc2');
add_block('simulink/Math Operations/Sum', [C '/SumdV'], 'Position', [385 66 410 96], 'Inputs', '+-', 'IconShape', 'round');
add_block('simulink/Math Operations/Gain', [C '/Knp'], 'Position', [425 66 460 96], 'Gain', 'knp');
add_block('simulink/Discontinuities/Saturation', [C '/SatNP'], 'Position', [470 66 505 96], ...
          'UpperLimit', '0.09', 'LowerLimit', '-0.09');
add_block('simulink/Signal Routing/Goto', [C '/GNP'], 'Position', [430 130 480 148], 'GotoTag', 'NPoff');
add_block('simulink/Signal Routing/Mux', [C '/Gates'], 'Position', [520 50 535 520], 'Inputs', '12');
add_block('simulink/Signal Attributes/Data Type Conversion', [C '/DTC'], ...
          'Position', [565 265 595 305], 'OutDataTypeStr', 'double');
add_block('simulink/Sinks/Out1', [C '/g'], 'Position', [625 270 655 285]);

%% 8. 门极分发 -----------------------------------------------------------
add_block('simulink/Signal Routing/Demux', [mdl '/GateDemux'], ...
          'Position', [820 900 830 1260], 'Outputs', '12');
tags = cell(1,12);
for p = 1:3
    for k = 1:4
        tags{4*(p-1)+k} = sprintf('g%d%s', k, phName{p});
    end
end
for k = 1:12
    yb = 900 + 30*(k-1);
    add_block('simulink/Signal Routing/Goto', sprintf('%s/G_%d', mdl, k), ...
              'Position', [855 yb 910 yb+18], 'GotoTag', tags{k});
end
for p = 1:3
    s = phName{p};
    for k = 1:4
        bI = sprintf('%s/S%d%s', mdl, k, s);
        gp = port_pos(bI, 'Inport', 1);
        add_block('simulink/Signal Routing/From', sprintf('%s/From_S%d%s', mdl, k, s), ...
                  'Position', [gp(1)-90 gp(2)-48 gp(1)-20 gp(2)-30], 'GotoTag', tags{4*(p-1)+k});
    end
end

%% 9. 显示与记录 ---------------------------------------------------------
for p = 1:3
    s = phName{p}; yl = yLoad(p);
    add_block('simulink/Signal Routing/Goto', sprintf('%s/GU_%s', mdl, s), ...
              'Position', [xVM+90 yl+10 xVM+150 yl+28], 'GotoTag', ['u_' s]);
    add_block('simulink/Signal Routing/Goto', sprintf('%s/GI_%s', mdl, s), ...
              'Position', [xCM+45 yl-45 xCM+105 yl-27], 'GotoTag', ['i_' s]);
end

grpName = {'uabc','uab','iabc'};
grpTags = {{'u_a','u_b','u_c'}, {'u_a','u_b'}, {'i_a','i_b','i_c'}};
y0 = 900;
for g = 1:3
    tg = grpTags{g}; n = numel(tg);
    for k = 1:n
        add_block('simulink/Signal Routing/From', sprintf('%s/F%d_%d', mdl, g, k), ...
                  'Position', [120 y0+30*(k-1) 180 y0+30*(k-1)+18], 'GotoTag', tg{k});
    end
    if g == 2
        add_block('simulink/Math Operations/Sum', [mdl '/Sum_uab'], ...
                  'Position', [230 y0+8 260 y0+38], 'Inputs', '+-', 'IconShape', 'round');
    else
        add_block('simulink/Signal Routing/Mux', sprintf('%s/Mux%d', mdl, g), ...
                  'Position', [230 y0 240 y0+80], 'Inputs', num2str(n));
    end
    add_block('simulink/Sinks/Scope', sprintf('%s/Scope_%s', mdl, grpName{g}), ...
              'Position', [300 y0+25 330 y0+65]);
    y0 = y0 + 130;
end
ytags = {'u_a','u_b','u_c','i_a','i_b','i_c'};
for k = 1:6
    add_block('simulink/Signal Routing/From', sprintf('%s/FY_%d', mdl, k), ...
              'Position', [120 1300+30*(k-1) 180 1318+30*(k-1)], 'GotoTag', ytags{k});
end
add_block('simulink/Signal Routing/Mux', [mdl '/MuxY'], 'Position', [230 1290 240 1470], 'Inputs', '6');
add_block('simulink/Sinks/To Workspace', [mdl '/yout'], 'Position', [300 1360 360 1390], ...
          'VariableName', 'yout', 'SaveFormat', 'Structure With Time', 'SampleTime', 'Ts');

%% 10. 连线 -------------------------------------------------------------
% ---- 控制器内部 ----
for p = 1:3
    s = phName{p};
    ln([C '/Ref_' s], 'Outport', 1, [C '/SumRef_' s], 'Inport', 1, 'h');
    ln([C '/FNP_' s], 'Outport', 1, [C '/SumRef_' s], 'Inport', 2, 'v');
    ln([C '/SumRef_' s], 'Outport', 1, [C '/P_' s], 'Inport', 1, 'h');
    ln([C '/Carr_up'], 'Outport', 1, [C '/P_' s], 'Inport', 2, 'h');
    ln([C '/SumRef_' s], 'Outport', 1, [C '/N_' s], 'Inport', 1, 'v');
    ln([C '/Carr_dn'], 'Outport', 1, [C '/N_' s], 'Inport', 2, 'h');
    ln([C '/P_' s], 'Outport', 1, [C '/OR_' s], 'Inport', 1, 'h');
    ln([C '/N_' s], 'Outport', 1, [C '/OR_' s], 'Inport', 2, 'h');
    ln([C '/OR_' s], 'Outport', 1, [C '/O_' s], 'Inport', 1, 'h');
end
% ---- 中点平衡环节 ----
ln([C '/FromVc1'], 'Outport', 1, [C '/SumdV'], 'Inport', 1, 'h');
ln([C '/FromVc2'], 'Outport', 1, [C '/SumdV'], 'Inport', 2, 'h');
ln([C '/SumdV'], 'Outport', 1, [C '/Knp'], 'Inport', 1, 'h');
ln([C '/Knp'], 'Outport', 1, [C '/SatNP'], 'Inport', 1, 'h');
ln([C '/SatNP'], 'Outport', 1, [C '/GNP'], 'Inport', 1, 'v');

for p = 1:3
    s = phName{p}; k0 = 4*(p-1);
    ln([C '/P_' s], 'Outport', 1, [C '/Gates'], 'Inport', k0+1, 'h');
    ln([C '/O_' s], 'Outport', 1, [C '/Gates'], 'Inport', k0+2, 'h');
    ln([C '/O_' s], 'Outport', 1, [C '/Gates'], 'Inport', k0+3, 'v');
    ln([C '/N_' s], 'Outport', 1, [C '/Gates'], 'Inport', k0+4, 'h');
end
ln([C '/Gates'], 'Outport', 1, [C '/DTC'], 'Inport', 1, 'h');
ln([C '/DTC'], 'Outport', 1, [C '/g'], 'Inport', 1, 'h');

% ---- 门极 ----
ln([mdl '/Controller'], 'Outport', 1, [mdl '/GateDemux'], 'Inport', 1, 'h');
for k = 1:12
    ln(sprintf('%s/GateDemux', mdl), 'Outport', k, sprintf('%s/G_%d', mdl, k), 'Inport', 1, 'h');
end
for p = 1:3
    s = phName{p};
    for k = 1:4
        ln(sprintf('%s/From_S%d%s', mdl, k, s), 'Outport', 1, ...
           sprintf('%s/S%d%s', mdl, k, s), 'Inport', 1, 'h');
    end
end

% ---- 直流母线 ----
ln([mdl '/Vm_C1'], 'LConn', 1, [mdl '/C1'], 'LConn', 1, 'h');
ln([mdl '/Vm_C1'], 'LConn', 2, [mdl '/C1'], 'RConn', 1, 'h');
ln([mdl '/Vm_C1'], 'Outport', 1, [mdl '/GVc1'], 'Inport', 1, 'h');
ln([mdl '/Vm_C2'], 'LConn', 1, [mdl '/C2'], 'LConn', 1, 'h');
ln([mdl '/Vm_C2'], 'LConn', 2, [mdl '/C2'], 'RConn', 1, 'h');
ln([mdl '/Vm_C2'], 'Outport', 1, [mdl '/GVc2'], 'Inport', 1, 'h');
ln([mdl '/Vdc'], 'RConn', 1, [mdl '/Rs'], 'LConn', 1, 'v');
ln([mdl '/Rs'], 'RConn', 1, [mdl '/C1'], 'LConn', 1, 'h');
ln([mdl '/C1'], 'LConn', 1, [mdl '/S1a'], 'LConn', 1, 'h');
ln([mdl '/S1a'], 'LConn', 1, [mdl '/S1b'], 'LConn', 1, 'h');
ln([mdl '/S1b'], 'LConn', 1, [mdl '/S1c'], 'LConn', 1, 'h');
ln([mdl '/Vdc'], 'LConn', 1, [mdl '/C2'], 'RConn', 1, 'v');
ln([mdl '/C2'], 'RConn', 1, [mdl '/S4a'], 'RConn', 1, 'h');
ln([mdl '/S4a'], 'RConn', 1, [mdl '/S4b'], 'RConn', 1, 'h');
ln([mdl '/S4b'], 'RConn', 1, [mdl '/S4c'], 'RConn', 1, 'h');
% 中点
ln([mdl '/GND_N'], 'LConn', 1, [mdl '/C1'], 'RConn', 1, 'v');
ln([mdl '/C1'], 'RConn', 1, [mdl '/C2'], 'LConn', 1, 'v');
ln([mdl '/C1'], 'RConn', 1, [mdl '/S3a'], 'LConn', 1, 'v');
ln([mdl '/C1'], 'RConn', 1, [mdl '/S3b'], 'LConn', 1, 'v');
ln([mdl '/C1'], 'RConn', 1, [mdl '/S3c'], 'LConn', 1, 'v');

% ---- 桥臂与钳位 ----
for p = 1:3
    s = phName{p};
    ln(sprintf('%s/S1%s', mdl, s), 'RConn', 1, sprintf('%s/S4%s', mdl, s), 'LConn', 1, 'v');
    ln(sprintf('%s/S1%s', mdl, s), 'RConn', 1, sprintf('%s/S2%s', mdl, s), 'LConn', 1, 'v');
    ln(sprintf('%s/S2%s', mdl, s), 'RConn', 1, sprintf('%s/S3%s', mdl, s), 'RConn', 1, 'h');
    % 反并联二极管
    ln(sprintf('%s/D1%s', mdl, s), 'RConn', 1, sprintf('%s/S1%s', mdl, s), 'LConn', 1, 'h');
    ln(sprintf('%s/D1%s', mdl, s), 'LConn', 1, sprintf('%s/S1%s', mdl, s), 'RConn', 1, 'h');
    ln(sprintf('%s/D4%s', mdl, s), 'RConn', 1, sprintf('%s/S4%s', mdl, s), 'LConn', 1, 'h');
    ln(sprintf('%s/D4%s', mdl, s), 'LConn', 1, sprintf('%s/S4%s', mdl, s), 'RConn', 1, 'h');
    ln(sprintf('%s/D2%s', mdl, s), 'RConn', 1, sprintf('%s/S2%s', mdl, s), 'LConn', 1, 'v');
    ln(sprintf('%s/D2%s', mdl, s), 'LConn', 1, sprintf('%s/S2%s', mdl, s), 'RConn', 1, 'v');
    % D3 与 S3 反并联：阳极(E=M) 网络 S3.RConn，阴极(C=N) 网络 S3.LConn
    ln(sprintf('%s/D3%s', mdl, s), 'LConn', 1, sprintf('%s/S3%s', mdl, s), 'RConn', 1, 'v');
    ln(sprintf('%s/D3%s', mdl, s), 'RConn', 1, sprintf('%s/S3%s', mdl, s), 'LConn', 1, 'v');
    % 输出
    ln(sprintf('%s/S1%s', mdl, s), 'RConn', 1, sprintf('%s/i_%s', mdl, s), 'LConn', 1, 'v');
    ln(sprintf('%s/S1%s', mdl, s), 'RConn', 1, sprintf('%s/u_%s', mdl, s), 'LConn', 1, 'v');
end

% ---- 负载 ----
for p = 1:3
    s = phName{p};
    ln(sprintf('%s/i_%s', mdl, s), 'RConn', 1, sprintf('%s/Load_%s', mdl, s), 'LConn', 1, 'h');
end
ln([mdl '/Load_a'], 'RConn', 1, [mdl '/Load_b'], 'RConn', 1, 'v');
ln([mdl '/Load_b'], 'RConn', 1, [mdl '/Load_c'], 'RConn', 1, 'v');

% ---- 测量 ----
for p = 1:3
    s = phName{p};
    ln(sprintf('%s/u_%s', mdl, s), 'LConn', 2, sprintf('%s/GND_%s', mdl, s), 'LConn', 1, 'v');
    ln(sprintf('%s/u_%s', mdl, s), 'Outport', 1, sprintf('%s/GU_%s', mdl, s), 'Inport', 1, 'h');
    ln(sprintf('%s/i_%s', mdl, s), 'Outport', 1, sprintf('%s/GI_%s', mdl, s), 'Inport', 1, 'h');
end

% ---- 显示 ----
for g = 1:3
    n = numel(grpTags{g});
    blkName = 'Sum_uab';
    if g ~= 2, blkName = sprintf('Mux%d', g); end
    for k = 1:n
        ln(sprintf('%s/F%d_%d', mdl, g, k), 'Outport', 1, ...
           sprintf('%s/%s', mdl, blkName), 'Inport', k, 'h');
    end
    ln(sprintf('%s/%s', mdl, blkName), 'Outport', 1, ...
       sprintf('%s/Scope_%s', mdl, grpName{g}), 'Inport', 1, 'h');
end
for k = 1:6
    ln(sprintf('%s/FY_%d', mdl, k), 'Outport', 1, [mdl '/MuxY'], 'Inport', k, 'h');
end
ln([mdl '/MuxY'], 'Outport', 1, [mdl '/yout'], 'Inport', 1, 'h');

%% 11. 保存 -------------------------------------------------------------
save_system(mdl, [mdl '.slx']);
fprintf('模型已生成：%s\n', fullfile(pwd, [mdl '.slx']));
end

%% ---------------- 辅助函数 ----------------
function p = port_pos(b, fld, i)
h = get_param(b, 'PortHandles');
p = get_param(h.(fld)(i), 'Position');
end

function shift_port(b, fld, i, target)
pp = port_pos(b, fld, i);
d = target - pp;
pos = get_param(b, 'Position');
set_param(b, 'Position', [pos(1)+d(1) pos(2)+d(2) pos(3)+d(1) pos(4)+d(2)]);
end

function ln(a, fa, ia, b, fb, ib, corner)
hA = get_param(a, 'PortHandles');
hB = get_param(b, 'PortHandles');
pa = get_param(hA.(fa)(ia), 'Position');
pb = get_param(hB.(fb)(ib), 'Position');
sys = get_param(a, 'Parent');
try
    h = add_line(sys, hA.(fa)(ia), hB.(fb)(ib));
    if abs(pa(1)-pb(1)) > 0.5 && abs(pa(2)-pb(2)) > 0.5
        if corner == 'h'
            wp = [pb(1) pa(2)];
        else
            wp = [pa(1) pb(2)];
        end
        set_param(h, 'Points', [pa; wp; pb]);
    end
catch err
    fprintf(2, '[连线失败] %s -> %s : %s\n', a, b, err.message);
end
end
