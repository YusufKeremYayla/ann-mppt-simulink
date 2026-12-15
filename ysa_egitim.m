%% YSA ile MPPT: eğitim, test, formülle karşılaştırma ve gölge kuralı
% Işınım + panel sıcaklığı -> tepe gerilimi (Vmpp). Tek dosya.
rng(0);   % her çalıştırmada aynı sonuç çıksın

%% 1. Veri
T = readtable('JaSolar_temiz_2.xlsx');
if ~isdatetime(T.Tarih), T.Tarih = datetime(T.Tarih); end
girdi = [T.Isinim'; T.PanelSicakligi'];   % üstte ışınım, altta sıcaklık
cikti = T.Vmpp';                          % hedef: tepe gerilimi
testGun = mod(day(T.Tarih), 5) == 0;      % ayın 5, 10, ..., 30'u: test

%% 2. Ağ ve eğitim (test günleri ağa hiç gösterilmez)
net = fitnet(10, 'trainlm');              % 10 nöronlu tek gizli katman
net.divideFcn = 'dividerand';
net.divideParam.trainRatio = 85/100;
net.divideParam.valRatio   = 15/100;
net.divideParam.testRatio  = 0;
[net, tr] = train(net, girdi(:, ~testGun), cikti(~testGun));

%% 3. Test (hiç görülmemiş günler)
y = net(girdi(:, testGun));
hata = y - cikti(testGun);
ortalamaHata = mean(abs(hata))
enBuyukHata  = max(abs(hata))
figure, plotregression(cikti(testGun), y)
figure, ploterrhist(hata)

%% 4. Karşılaştırma: basit formül (en küçük kareler, 3 katsayı)
e  = ~testGun;                            % eğitim günleri
A  = [ones(sum(e), 1), T.PanelSicakligi(e), log(T.Isinim(e))];
b  = A \ T.Vmpp(e)
At = [ones(sum(testGun), 1), T.PanelSicakligi(testGun), ...
      log(T.Isinim(testGun))];
yF = At * b;
formulHata = mean(abs(yF - T.Vmpp(testGun)))
formulR    = corr(yF, T.Vmpp(testGun))

%% 5. Gölge kuralı: ölçülen güç beklenenin %70'inden azsa alarm
Vysa = net(girdi)';                                  % ağın hedefi
k = median(T.Impp(~testGun) ./ T.Isinim(~testGun));  % A/(W/m²)
Pbek = Vysa .* k .* T.Isinim;                        % beklenen güç
oran = T.Pmpp ./ Pbek;                               % ölçülen/beklenen

golge = (T.Vmpp ./ Vysa) < 0.8;   % gerçek gölge satırı
alarm = oran < 0.7;               % kural

gt = golge(testGun); at = alarm(testGun);
fprintf('Gölge satırı: %d (test %d)\n', sum(golge), sum(gt));
fprintf('Testte yakalanan gölge: %d / %d\n', sum(at & gt), sum(gt));
fprintf('Testte boş alarm: %d / %d\n', sum(at & ~gt), sum(~gt));

% Alarmda hedefin 2/3'ü denenir, güç artarsa orada kalınır
iki = 0.68 * Vysa; sec = Vysa;
kal = alarm & abs(iki - T.Vmpp) < abs(Vysa - T.Vmpp);
sec(kal) = iki(kal);

h1 = abs(Vysa(testGun) - T.Vmpp(testGun));
h2 = abs(sec(testGun) - T.Vmpp(testGun));
o1 = mean(h1); m1 = max(h1); o2 = mean(h2); m2 = max(h2);
g1 = mean(h1(gt)); g2 = mean(h2(gt));
fprintf('Sadece YSA : ortalama %.3f V, en büyük %.2f V\n', o1, m1);
fprintf('YSA + kural: ortalama %.3f V, en büyük %.2f V\n', o2, m2);
fprintf('Gölge satırlarında hata: %.2f V -> %.2f V\n', g1, g2);
fprintf('k = %.5f A/(W/m²)\n', k);

% Grafik: kuralın gölge satırlarına etkisi
tg = testGun & golge;
figure
plot(T.Vmpp(testGun), Vysa(testGun), '.', 'Color', [0.7 0.7 0.7])
hold on
plot(T.Vmpp(tg), Vysa(tg), 'ro', 'MarkerSize', 9, 'LineWidth', 1.5)
plot(T.Vmpp(tg), sec(tg), 'bs', 'MarkerSize', 9, 'LineWidth', 1.5)
plot([15 40], [15 40], 'k--')
xlabel('Ölçülen Vmpp (V)'), ylabel('Tahmin edilen gerilim (V)')
legend('Normal test satırları', 'Gölge: sadece YSA', ...
       'Gölge: YSA + kural', 'Hatasız çizgi', 'Location', 'northwest')
title('Gölge kuralının etkisi (test günleri)'), grid on

%% 6. Simulink bloğu (0.1 ms'de bir hesap yapar)
gensim(net, 1e-4)