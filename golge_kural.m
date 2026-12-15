%% Gölge kuralı: ölçülen güç beklenenin %70'inden azsa gölge var
% Önce ysa_egitim.m'yi çalıştır: workspace'te "net" (tepe gerilimi ağı) olmalı.
if ~exist('net', 'var')
    error('Önce ysa_egitim.m dosyasını çalıştır, "net" ağı lazım.');
end
T = readtable('JaSolar_temiz_2.xlsx');
if ~isdatetime(T.Tarih), T.Tarih = datetime(T.Tarih); end
testGun = mod(day(T.Tarih), 5) == 0;

Vysa = net([T.Isinim'; T.PanelSicakligi'])';            % YSA'nın hedef gerilimi
k = median(T.Impp(~testGun) ./ T.Isinim(~testGun));      % 1 W/m² ışınımda tepe akımı
Pbek = Vysa .* k .* T.Isinim;                            % beklenen güç
oran = T.Pmpp ./ Pbek;                                   % ölçülen güç / beklenen güç

golge = (T.Vmpp ./ Vysa) < 0.8;                          % gerçek gölge satırı (YSA çok yanılmış)
alarm = oran < 0.7;                                      % kural: güç beklenenin %70'inden az

gt = golge(testGun); at = alarm(testGun);
fprintf('Gölge satırı: %d (test %d)\n', sum(golge), sum(gt));
fprintf('Testte yakalanan gölge: %d / %d\n', sum(at & gt), sum(gt));
fprintf('Testte boş alarm: %d / %d\n', sum(at & ~gt), sum(~gt));

% Alarm gelince hedefin 2/3'ü denenir, güç artarsa orada kalınır
iki = 0.68 * Vysa; sec = Vysa;
kal = alarm & abs(iki - T.Vmpp) < abs(Vysa - T.Vmpp);
sec(kal) = iki(kal);

h1 = abs(Vysa(testGun) - T.Vmpp(testGun));
h2 = abs(sec(testGun) - T.Vmpp(testGun));
fprintf('Sadece YSA         : ortalama %.3f V, en büyük %.2f V\n', mean(h1), max(h1));
fprintf('YSA + gölge kuralı : ortalama %.3f V, en büyük %.2f V\n', mean(h2), max(h2));
fprintf('Gölge satırlarında hata: %.2f V -> %.2f V\n', mean(h1(gt)), mean(h2(gt)));
fprintf('k = %.5f A/(W/m²)\n', k);