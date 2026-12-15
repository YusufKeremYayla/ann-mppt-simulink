%% Gölge testi ve gölge kuralı: MPPT.slx'in kopyası (MPPT_golge.slx) üzerinde
% Orijinal MPPT.slx'e dokunulmaz. Her çalıştırmada kopya baştan oluşturulur.
m = 'MPPT_golge';
if bdIsLoaded(m), close_system(m, 0); end
copyfile('MPPT.slx', [m '.slx'], 'f');
load_system(m);
n = [m '/NNmppt'];
L = @(a, b) add_line(m, a, b, 'autorouting', 'on');

%% 1. Paneli 3 gruba böl: her grup 20 hücre (60 hücrenin üçte biri)
pv3 = [m '/PV Array'];
set_param(pv3, 'Ncell', '20', 'Voc', '13.51', 'Vm', '11.0533');
set_param(pv3, 'Rs', '0.094687', 'Rsh', '143.0919');
set_param(pv3, 'Name', 'PV Grup 3');
pv3 = [m '/PV Grup 3'];
p = get_param(pv3, 'Position');
add_block(pv3, [m '/PV Grup 1'], 'Position', p + [0 -240 0 -240]);
add_block(pv3, [m '/PV Grup 2'], 'Position', p + [0 -120 0 -120]);
P1 = get_param([m '/PV Grup 1'], 'PortHandles');
P2 = get_param([m '/PV Grup 2'], 'PortHandles');
P3 = get_param(pv3, 'PortHandles');

% (+) hattı: eskiden panelden RL ve RC'ye gidiyordu, artık Grup 1'den
% bir akım ölçerin üzerinden gidecek (panelin gerçek akımı buradan ölçülür)
RL = get_param([m '/RL'], 'PortHandles');
RC = get_param([m '/RC'], 'PortHandles');
delete_line(get_param(P3.RConn(1), 'Line'));
add_block([m '/Current Measurement'], [m '/Ipv olcum'], ...
    'Position', [p(3)+40 p(2)-300 p(3)+70 p(2)-270]);
CM = get_param([m '/Ipv olcum'], 'PortHandles');
L(P1.RConn(1), CM.LConn(1));
if get_param(RL.LConn(1), 'Line') == -1
    L(CM.RConn(1), RL.LConn(1));
else
    L(RL.LConn(1), CM.RConn(1));   % RL ile RC hâlâ bağlıysa ölçer o düğüme eklenir
end
if get_param(RC.LConn(1), 'Line') == -1, L(CM.RConn(1), RC.LConn(1)); end
% seri bağlantı: Grup 1 (-) -> Grup 2 (+), Grup 2 (-) -> Grup 3 (+)
L(P1.RConn(2), P2.RConn(1));
L(P2.RConn(2), P3.RConn(1));

% her gruba ters yönde atlatma diyotu (anot grubun -, katot grubun + ucuna)
for k = 1:3
    g = sprintf('%s/PV Grup %d', m, k);
    pk = get_param(g, 'Position');
    db = sprintf('%s/Bypass %d', m, k);
    add_block([m '/Diode4'], db, 'Position', ...
        [pk(3)+45 pk(2)+25 pk(3)+75 pk(4)-25], 'UseSnubber', '1', 'Cs', 'inf');
    D = get_param(db, 'PortHandles');
    G = get_param(g, 'PortHandles');
    L(G.RConn(2), D.LConn(1));
    L(G.RConn(1), D.RConn(1));
    % grubun uçlarına küçük kondansatör (çözücü için, 10 µF)
    cb = sprintf('%s/Cgrup %d', m, k);
    add_block([m '/RC'], cb, 'Capacitance', '10e-6', ...
        'Position', [pk(3)+95 pk(2)+25 pk(3)+125 pk(4)-25]);
    C = get_param(cb, 'PortHandles');
    L(G.RConn(1), C.LConn(1));
    L(G.RConn(2), C.RConn(1));
end

% panelin gerçek gerilimi: Grup 1 (+) ile Grup 3 (-) arası
add_block([m '/Voltage Measurement'], [m '/Vpv olcum'], ...
    'Position', [p(3)+40 p(2)-360 p(3)+70 p(2)-320]);
VM = get_param([m '/Vpv olcum'], 'PortHandles');
L(P1.RConn(1), VM.LConn(1));
L(P3.RConn(2), VM.LConn(2));

%% 2. Işınım ve sıcaklık: Grup 1 gölgede (1-4 s arası ışığın %30'u)
add_block('simulink/Sources/Clock', [m '/Saat'], ...
    'Position', [p(1)-330 p(2)-235 p(1)-300 p(2)-205]);
add_block('simulink/Lookup Tables/1-D Lookup Table', [m '/Golge orani'], ...
    'Position', [p(1)-260 p(2)-240 p(1)-200 p(2)-200], ...
    'BreakpointsForDimension1', '[0 0.999 1 3.999 4 1e6]', ...
    'Table', '[1 1 0.3 0.3 1 1]');
add_block('simulink/Signal Routing/From', [m '/Irr G1'], 'GotoTag', 'Irradiation', ...
    'Position', [p(1)-260 p(2)-190 p(1)-180 p(2)-170]);
add_block('simulink/Math Operations/Product', [m '/Golge isinimi'], ...
    'Position', [p(1)-140 p(2)-235 p(1)-110 p(2)-195]);
add_block('simulink/Signal Routing/From', [m '/T G1'], 'GotoTag', 'T', ...
    'Position', [p(1)-90 p(2)-190 p(1)-40 p(2)-170]);
add_block('simulink/Signal Routing/From', [m '/Irr G2'], 'GotoTag', 'Irradiation', ...
    'Position', [p(1)-140 p(2)-110 p(1)-60 p(2)-90]);
add_block('simulink/Signal Routing/From', [m '/T G2'], 'GotoTag', 'T', ...
    'Position', [p(1)-90 p(2)-70 p(1)-40 p(2)-50]);
L('Saat/1', 'Golge orani/1');
L('Golge orani/1', 'Golge isinimi/1');
L('Irr G1/1', 'Golge isinimi/2');
L('Golge isinimi/1', 'PV Grup 1/1');
L('T G1/1', 'PV Grup 1/2');
L('Irr G2/1', 'PV Grup 2/1');
L('T G2/1', 'PV Grup 2/2');

%% 3. Ölçümler: Vpv ve Ipv artık gerçek ölçerlerden gelir
bs = [m '/Bus' newline 'Selector'];
B = get_param(bs, 'PortHandles');
delete_line(get_param(B.Outport(1), 'Line'));
delete_line(get_param(B.Outport(2), 'Line'));
L('Ipv olcum/1', 'Ipv/1');
L('Vpv olcum/1', 'Vpv/1');

%% 4. Kural: NNmppt içinde YSA ile PI arasına girer
sc = [n '/shadow_control'];
kod = {
'function V_ref = golge_kontrol(V_ysa, P_pv, Isinim, kural, zaman)'
'% Gölge kuralı: güç beklenenin yüzde 70 inden azsa hedefin 2/3 ü denenir.'
'% Güç artarsa 2/3 te kalınır; ara ara YSA hedefi yeniden denenir.'
'% P_pv: ölçülen güç (bu simülasyonda yük gücü, Vbus^2/50)'
'persistent durum t0 Pref'
'if isempty(durum), durum = 0; t0 = 0; Pref = 0; end'
'bekle  = 0.25;      % yeni hedefe oturma süresi (s), PI yaklaşık 0,2 s de oturur'
'tekrar = 1;         % 2/3 teyken YSA hedefini yeniden deneme aralığı (s)'
'k = 0.00946;        % 1 W/m2 ışınımda tepe akımı (A)'
'P_bek = V_ysa * k * Isinim;   % beklenen güç'
't = zaman - t0;'
'V_ref = V_ysa;'
'if kural == 0'
'    durum = 0; t0 = zaman;'
'    return'
'end'
'switch durum'
'    case 0   % normal: YSA hedefi'
'        if t > bekle && P_bek > 10 && P_pv < 0.7 * P_bek'
'            Pref = P_pv; durum = 1; t0 = zaman;'
'        end'
'    case 1   % 2/3 deneniyor'
'        V_ref = 0.68 * V_ysa;'
'        if t > bekle'
'            if P_pv > Pref, durum = 2; else, durum = 0; end'
'            t0 = zaman;'
'        end'
'    case 2   % 2/3 te kalınıyor'
'        V_ref = 0.68 * V_ysa;'
'        if t > tekrar'
'            Pref = P_pv; durum = 3; t0 = zaman;'
'        end'
'    otherwise   % YSA hedefi yeniden deneniyor'
'        if t > bekle'
'            if P_pv > Pref, durum = 0; else, durum = 2; end'
'            t0 = zaman;'
'        end'
'end'
'end'
};
ch = find(sfroot, '-isa', 'Stateflow.EMChart', 'Path', sc);
ch.Script = strjoin(kod, newline);
ch.ChartUpdate = 'DISCRETE';
ch.SampleTime = '1e-4';      % kural 0,1 ms'de bir çalışır

% Kural gücü yükten okur: yük gücü = Vbus^2 / 50 ohm. Seri bağlı PV bloklarında
% anlık panel gücü (Vpv x Ipv) gölgede güvenilir çıkmadığı için bu yol seçildi.
add_block('simulink/Signal Routing/From', [m '/Vbus kural'], 'GotoTag', 'V_bus', ...
    'Position', [p(1) p(4)+430 p(1)+50 p(4)+450]);
add_block('simulink/Math Operations/Math Function', [m '/Kare'], 'Operator', 'square', ...
    'Position', [p(1)+80 p(4)+425 p(1)+110 p(4)+455]);
add_block('simulink/Math Operations/Gain', [m '/Yuk direnci'], 'Gain', '1/50', ...
    'Position', [p(1)+140 p(4)+425 p(1)+170 p(4)+455]);
add_block('simulink/Signal Routing/Goto', [m '/Pyuk'], 'GotoTag', 'Pyuk', ...
    'TagVisibility', 'global', 'Position', [p(1)+200 p(4)+430 p(1)+250 p(4)+450]);
L('Vbus kural/1', 'Kare/1');
L('Kare/1', 'Yuk direnci/1');
L('Yuk direnci/1', 'Pyuk/1');
set_param([n '/Ppv'], 'GotoTag', 'Pyuk');

A = get_param([n '/Add'], 'PortHandles');
delete_line(get_param(A.Inport(2), 'Line'));
q = get_param(sc, 'Position');
add_block('simulink/Sources/Constant', [n '/kural_acik'], 'Value', '1', ...
    'Position', [q(1)-110 q(4)+15 q(1)-60 q(4)+40]);
add_block('simulink/Sources/Clock', [n '/Saat'], ...
    'Position', [q(1)-100 q(4)+55 q(1)-70 q(4)+85]);
set_param([n '/Scope'], 'NumInputPorts', '3');
Ln = @(a, b) add_line(n, a, b, 'autorouting', 'on');
Ln('Function Fitting Neural Network/1', 'shadow_control/1');
Ln('shadow_control/1', 'Add/2');
Ln('kural_acik/1', 'shadow_control/4');
Ln('Saat/1', 'shadow_control/5');
Ln('shadow_control/1', 'Scope/3');
SC = get_param([n '/Scope'], 'PortHandles');
if get_param(SC.Inport(2), 'Line') == -1
    Ln('Function Fitting Neural Network/1', 'Scope/2');
end

%% 5. Kayıt: panel gücü ve gerilimi çalışma alanına yazılır (0,1 ms'de bir)
add_block('simulink/Signal Routing/From', [m '/Ppv kayit'], 'GotoTag', 'Ppv', ...
    'Position', [p(1) p(4)+300 p(1)+50 p(4)+320]);
add_block('simulink/Sinks/To Workspace', [m '/Ppv_log'], 'VariableName', 'Ppv_log', ...
    'SaveFormat', 'Timeseries', 'Decimation', '100', ...
    'Position', [p(1)+90 p(4)+295 p(1)+170 p(4)+325]);
add_block('simulink/Signal Routing/From', [m '/Vpv kayit'], 'GotoTag', 'Vpv', ...
    'Position', [p(1) p(4)+340 p(1)+50 p(4)+360]);
add_block('simulink/Sinks/To Workspace', [m '/Vpv_log'], 'VariableName', 'Vpv_log', ...
    'SaveFormat', 'Timeseries', 'Decimation', '100', ...
    'Position', [p(1)+90 p(4)+335 p(1)+170 p(4)+365]);
L('Ppv kayit/1', 'Ppv_log/1');
L('Vpv kayit/1', 'Vpv_log/1');
add_block('simulink/Signal Routing/From', [m '/Vbus kayit'], 'GotoTag', 'V_bus', ...
    'Position', [p(1) p(4)+380 p(1)+50 p(4)+400]);
add_block('simulink/Sinks/To Workspace', [m '/Vbus_log'], 'VariableName', 'Vbus_log', ...
    'SaveFormat', 'Timeseries', 'Decimation', '100', ...
    'Position', [p(1)+90 p(4)+375 p(1)+170 p(4)+405]);
L('Vbus kayit/1', 'Vbus_log/1');

%% 6. Test ayarı: sabit 1000 W/m², 25 °C, 6 s
set_param([m '/Manual Switch'], 'sw', '0');
set_param(m, 'StopTime', '6');
save_system(m);
disp('Model hazır: MPPT_golge.slx');
