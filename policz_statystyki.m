function [T_kreg, T_kreg_suwak, T_calosc, T_calosc_suwak] = policz_statystyki(folderImages, folderMasks)
liczba_obrazow = 40;
skale = 0.5:0.1:2.0; % zakres wartosci suwaka
nazwy_wariantow = {'Pojedynczy krag 1.0'; 'Pojedynczy krag suwak'; 'Caly kregoslup 1.0'; 'Caly kregoslup suwak'};
nazwy_arkuszy   = {'Pojedynczy_krag', 'Pojedynczy_krag_suwak', 'Caly_kregoslup', 'Caly_kregoslup_suwak'};
plik_punktow = 'punkty_startowe.mat';
if isfile(plik_punktow)
    load(plik_punktow, 'punkty');
else
    punkty = zeros(liczba_obrazow, 2);
end
% Macierze na wyniki: wiersze to kolejne obrazy, kolumny to 4 warianty
nazwy_plikow      = strings(liczba_obrazow, 1);
wyniki_dice       = zeros(liczba_obrazow, 4);
wyniki_iou        = zeros(liczba_obrazow, 4);
wyniki_precyzja   = zeros(liczba_obrazow, 4);
wyniki_czulosc    = zeros(liczba_obrazow, 4);
wyniki_czas       = zeros(liczba_obrazow, 4);
najlepsza_skala   = ones(liczba_obrazow, 4);
kreg_tol          = zeros(liczba_obrazow, 1);
wykryte_kregi     = zeros(liczba_obrazow, 2);
ref_liczba_kregow = zeros(liczba_obrazow, 1);
for i = 1:liczba_obrazow
    nazwa_pliku = [int2str(i), '.png'];
    nazwy_plikow(i) = nazwa_pliku;
    obraz = double(imread(fullfile(folderImages, nazwa_pliku)));
    maska_ekspercka = imread(fullfile(folderMasks, nazwa_pliku));
    % Klikniecie punktu startowego jesli nie byl jeszcze zapisany
    if all(punkty(i, :) == 0)
        okno_klik = figure;
        imshow(obraz, []);
        title(['Obraz ' int2str(i) '/' int2str(liczba_obrazow) ' - kliknij w srodek srodkowego kregu']);
        while true
            [klik_x, klik_y] = ginput(1);
            kolumna = max(1, min(size(obraz, 2), round(klik_x)));
            wiersz  = max(1, min(size(obraz, 1), round(klik_y)));
            if maska_ekspercka(wiersz, kolumna) > 0
                break; % trafione w krag
            end
            title('Kliknij jeszcze raz w srodek kregu');
        end
        close(okno_klik);
        punkty(i, :) = [kolumna, wiersz];
        save(plik_punktow, 'punkty');
    end
    kolumna = punkty(i, 1);
    wiersz  = punkty(i, 2);
    % Pojedynczy krag dla domyslnej skali 1.0
    tic;
    [maska_kreg, kreg_tol(i)] = segment_vertebra(obraz, kolumna, wiersz, 1.0);
    wyniki_czas(i, 1) = toc;
    etykieta_kregu = maska_ekspercka(wiersz, kolumna);
    maska_wzorcowa_kreg = bwselect(maska_ekspercka == etykieta_kregu, kolumna, wiersz, 4);
    [wyniki_dice(i, 1), wyniki_iou(i, 1), wyniki_precyzja(i, 1), wyniki_czulosc(i, 1)] = policz_metryki(maska_kreg, maska_wzorcowa_kreg);
    % Pojedynczy krag z doborem najlepszej skali suwaka
    wyniki_dice(i, 2)     = wyniki_dice(i, 1);
    wyniki_iou(i, 2)      = wyniki_iou(i, 1);
    wyniki_precyzja(i, 2) = wyniki_precyzja(i, 1);
    wyniki_czulosc(i, 2)  = wyniki_czulosc(i, 1);
    wyniki_czas(i, 2)     = wyniki_czas(i, 1);
    for aktualna_skala = skale
        if round(aktualna_skala, 1) == 1
            continue;
        end
        tic;
        maska_test = segment_vertebra(obraz, kolumna, wiersz, aktualna_skala);
        czas_test = toc;
        [dice_test, iou_test, precyzja_test, czulosc_test] = policz_metryki(maska_test, maska_wzorcowa_kreg);
        if dice_test > wyniki_dice(i, 2)
            wyniki_dice(i, 2)     = dice_test;
            wyniki_iou(i, 2)      = iou_test;
            wyniki_precyzja(i, 2) = precyzja_test;
            wyniki_czulosc(i, 2)  = czulosc_test;
            wyniki_czas(i, 2)     = czas_test;
            najlepsza_skala(i, 2) = aktualna_skala;
        end
    end
    % Caly kregoslup dla domyslnej skali 1.0
    tic;
    [maska_calosc, punkty_kregow] = segment_lumbar_spine(obraz, kolumna, wiersz, 1.0);
    wyniki_czas(i, 3) = toc;
    maska_wzorcowa_calosc = false(size(maska_ekspercka));
    for numer_etykiety = 1:9
        fragment_kregu = (maska_ekspercka == numer_etykiety);
        if any(fragment_kregu(:))
            maska_wzorcowa_calosc = maska_wzorcowa_calosc | bwareafilt(fragment_kregu, 1);
        end
    end
    maska_wzorcowa_calosc = bwareaopen(maska_wzorcowa_calosc, round(0.003 * numel(maska_ekspercka)), 4);
    [wyniki_dice(i, 3), wyniki_iou(i, 3), wyniki_precyzja(i, 3), wyniki_czulosc(i, 3)] = policz_metryki(maska_calosc, maska_wzorcowa_calosc);
    wykryte_kregi(i, 1)  = size(punkty_kregow, 1);
    obiekty_wzorcowe     = bwconncomp(maska_wzorcowa_calosc);
    ref_liczba_kregow(i) = obiekty_wzorcowe.NumObjects;
    % Caly kregoslup z doborem najlepszej skali suwaka
    wyniki_dice(i, 4)     = wyniki_dice(i, 3);
    wyniki_iou(i, 4)      = wyniki_iou(i, 3);
    wyniki_precyzja(i, 4) = wyniki_precyzja(i, 3);
    wyniki_czulosc(i, 4)  = wyniki_czulosc(i, 3);
    wyniki_czas(i, 4)     = wyniki_czas(i, 3);
    wykryte_kregi(i, 2)   = wykryte_kregi(i, 1);
    for aktualna_skala = skale
        if round(aktualna_skala, 1) == 1
            continue;
        end
        tic;
        [maska_test, punkty_test] = segment_lumbar_spine(obraz, kolumna, wiersz, aktualna_skala);
        czas_test = toc;
        [dice_test, iou_test, precyzja_test, czulosc_test] = policz_metryki(maska_test, maska_wzorcowa_calosc);
        if dice_test > wyniki_dice(i, 4)
            wyniki_dice(i, 4)      = dice_test;
            wyniki_iou(i, 4)       = iou_test;
            wyniki_precyzja(i, 4)  = precyzja_test;
            wyniki_czulosc(i, 4)   = czulosc_test;
            wyniki_czas(i, 4)      = czas_test;
            wykryte_kregi(i, 2)    = size(punkty_test, 1);
            najlepsza_skala(i, 4)  = aktualna_skala;
        end
    end
    disp(['Obraz ' int2str(i) '/' int2str(liczba_obrazow) ...
          ' | Dice kreg 1.0: ' num2str(wyniki_dice(i, 1), 3) ...
          ', kreg suwak: ' num2str(wyniki_dice(i, 2), 3) ...
          ', calosc 1.0: ' num2str(wyniki_dice(i, 3), 3) ...
          ', calosc suwak: ' num2str(wyniki_dice(i, 4), 3)]);
end
% Tabele wynikowe dla wszystkich obrazow
T_kreg         = table(nazwy_plikow, wyniki_dice(:, 1), wyniki_iou(:, 1), wyniki_precyzja(:, 1), wyniki_czulosc(:, 1), wyniki_czas(:, 1), kreg_tol, 'VariableNames', {'Plik', 'Dice', 'IoU', 'Precyzja', 'Czulosc', 'Czas', 'Tolerancja'});
T_kreg_suwak   = table(nazwy_plikow, najlepsza_skala(:, 2), wyniki_dice(:, 2), wyniki_iou(:, 2), wyniki_precyzja(:, 2), wyniki_czulosc(:, 2), wyniki_czas(:, 2), 'VariableNames', {'Plik', 'Skala', 'Dice', 'IoU', 'Precyzja', 'Czulosc', 'Czas'});
T_calosc       = table(nazwy_plikow, wyniki_dice(:, 3), wyniki_iou(:, 3), wyniki_precyzja(:, 3), wyniki_czulosc(:, 3), wyniki_czas(:, 3), wykryte_kregi(:, 1), ref_liczba_kregow, 'VariableNames', {'Plik', 'Dice', 'IoU', 'Precyzja', 'Czulosc', 'Czas', 'Wykryte', 'Eksperckie'});
T_calosc_suwak = table(nazwy_plikow, najlepsza_skala(:, 4), wyniki_dice(:, 4), wyniki_iou(:, 4), wyniki_precyzja(:, 4), wyniki_czulosc(:, 4), wyniki_czas(:, 4), wykryte_kregi(:, 2), ref_liczba_kregow, 'VariableNames', {'Plik', 'Skala', 'Dice', 'IoU', 'Precyzja', 'Czulosc', 'Czas', 'Wykryte', 'Eksperckie'});
% Tabela podsumowujaca do konsoli i sprawozdania
srednia_dice = zeros(4, 1);
odch_dice    = zeros(4, 1);
mediana_dice = zeros(4, 1);
min_dice     = zeros(4, 1);
max_dice     = zeros(4, 1);
srednie_iou  = zeros(4, 1);
srednia_prec = zeros(4, 1);
srednia_czul = zeros(4, 1);
sredni_czas  = zeros(4, 1);
dobre_070    = zeros(4, 1); % ile zdjec ma Dice >= 0.70 i 0.80
dobre_080    = zeros(4, 1);
for k = 1:4
    srednia_dice(k) = mean(wyniki_dice(:, k));
    odch_dice(k)    = std(wyniki_dice(:, k));
    mediana_dice(k) = median(wyniki_dice(:, k));
    min_dice(k)     = min(wyniki_dice(:, k));
    max_dice(k)     = max(wyniki_dice(:, k));
    srednie_iou(k)  = mean(wyniki_iou(:, k));
    srednia_prec(k) = mean(wyniki_precyzja(:, k));
    srednia_czul(k) = mean(wyniki_czulosc(:, k));
    sredni_czas(k)  = mean(wyniki_czas(:, k));
    dobre_070(k)    = sum(wyniki_dice(:, k) >= 0.70);
    dobre_080(k)    = sum(wyniki_dice(:, k) >= 0.80);
end
Wariant = nazwy_wariantow;
T_podsumowanie = table(Wariant, srednia_dice, odch_dice, mediana_dice, min_dice, max_dice, ...
    srednie_iou, srednia_prec, srednia_czul, sredni_czas, dobre_070, dobre_080);
disp('=== PODSUMOWANIE WYNIKOW ===');
disp(T_podsumowanie);
% Zapis wszystkich tabel do Excela
plik_excel = 'statystyki_sprawozdanie.xlsx';
if isfile(plik_excel)
    delete(plik_excel);
end
writetable(T_podsumowanie, plik_excel, 'Sheet', 'Podsumowanie');
tabele = {T_kreg, T_kreg_suwak, T_calosc, T_calosc_suwak};
for k = 1:4
    writetable(tabele{k}, plik_excel, 'Sheet', nazwy_arkuszy{k});
end
% Wykresy pudelkowe metryk
figure;
for k = 1:4
    subplot(2, 2, k);
    boxplot([wyniki_dice(:, k), wyniki_iou(:, k), wyniki_precyzja(:, k), wyniki_czulosc(:, k)], 'Labels', {'Dice', 'IoU', 'Precyzja', 'Czulosc'});
    ylim([0 1]);
    ylabel('Wartosc');
    title(nazwy_wariantow{k});
    grid on;
end
saveas(gcf, 'wykresy_sprawozdanie.png');
% Wykresy slupkowe czasu
figure;
for k = 1:4
    subplot(4, 1, k);
    bar(1:liczba_obrazow, wyniki_czas(:, k));
    hold on;
    plot([0, liczba_obrazow + 1], [mean(wyniki_czas(:, k)), mean(wyniki_czas(:, k))], '--r');
    xlim([0, liczba_obrazow + 1]);
    xticks(1:liczba_obrazow);
    ylabel('Czas [s]');
    title([nazwy_wariantow{k} ' - srednia: ' num2str(mean(wyniki_czas(:, k)), 3) ' s']);
    grid on;
end
xlabel('Numer obrazu');
saveas(gcf, 'wykresy_czasy.png');
end
% Pomocnicza funkcja liczaca metryki jakosci segmentacji
function [wskaznik_dice, wskaznik_iou, precyzja, czulosc] = policz_metryki(maska, maska_ref)
wskaznik_dice = dice(maska, maska_ref);
wskaznik_iou  = jaccard(maska, maska_ref);
trafione      = sum(maska(:) & maska_ref(:));
nadmiarowe    = sum(maska(:) & ~maska_ref(:));
pominiete     = sum(~maska(:) & maska_ref(:));
precyzja      = trafione / max(1, trafione + nadmiarowe);
czulosc       = trafione / max(1, trafione + pominiete);
end