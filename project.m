%% Inicjalizacja
clc; clear; close all;
%% Wybor obrazu i trybu segmentacji
nrpliku = 20; % 1-40
tryb = 'statystyki'; % 'pojedynczy', 'calosc' albo 'statystyki'
folderImages = 'data/Images/';
folderMasks = 'data/Masks/';
if strcmp(tryb, 'statystyki')
    [T_kreg, T_kreg_suwak, T_calosc, T_calosc_suwak] = policz_statystyki(folderImages, folderMasks);
    return;
end
nazwa_pliku = [int2str(nrpliku), '.png'];
%% Wczytanie obrazu i maski eksperckiej
img_przed = double(imread([folderImages, nazwa_pliku]));
img_po = przygotowywanie_zdjecia(img_surowy);
maska_ekspercka = imread([folderMasks, nazwa_pliku]);
%% Segmentacja
if strcmp(tryb, 'pojedynczy')
    figure('Name', 'Wybór punktu');
    imshow(img_po, []);
    title('Kliknij na wybrany krąg');
    [x, y] = ginput(1);
    kolumna = round(x);
    wiersz = round(y);
    close;
    [maska_koncowa, tolerancja] = segment_vertebra(img_po, kolumna, wiersz);
    disp(['Dobrana tolerancja: ', num2str(tolerancja)]);
    prob_kreg = maska_ekspercka(wiersz, kolumna);
    if prob_kreg == 0
        warning('Kliknieto w tlo na masce eksperckiej!');
        referencja = false(size(maska_ekspercka));
    else
        referencja = bwselect(maska_ekspercka == prob_kreg, kolumna, wiersz, 4);
    end
    wspolrzedne_xy = [kolumna, wiersz];
elseif strcmp(tryb, 'calosc')
    figure('Name', 'Wybór kręgu startowego');
    imshow(img_po, []);
    title('Kliknij w środek środkowego kręgu lędźwiowego');
    [x, y] = ginput(1);
    close;
    [maska_koncowa, wspolrzedne_xy] = segment_lumbar_spine(img_po, round(x), round(y));
    disp(['[Tryb całość] Wykryto kręgów (ziaren): ', num2str(size(wspolrzedne_xy, 1))]);
    % Wydzielanie samych trzonow z maski eksperckiej
    referencja = false(size(maska_ekspercka));
    for k = 1:9
        kreg = (maska_ekspercka == k);
        if any(kreg(:))
            referencja = referencja | bwareafilt(kreg, 1);
        end
    end
    min_pole_trzonu = round(0.003 * numel(maska_ekspercka));
    referencja = bwareaopen(referencja, min_pole_trzonu, 4);
else
    error('Nieznany tryb! Ustaw zmienną tryb na ''pojedynczy'' lub ''calosc''.');
end
%% Ocena jakosci
wynik_dice = dice(maska_koncowa, referencja);
disp(['Plik: ', nazwa_pliku, ' | Wskaznik Dice: ', num2str(round(wynik_dice, 4))]);
%% Wizualizacja wynikow
figure('Name', ['Wynik segmentacji - ', nazwa_pliku], 'NumberTitle', 'off');
subplot(1, 3, 1);
imshow(img_po, []); hold on;
if ~isempty(wspolrzedne_xy)
    plot(wspolrzedne_xy(:,1), wspolrzedne_xy(:,2), 'g+', 'MarkerSize', 10, 'LineWidth', 1.5);
end
title(['Obraz + ziarna (', num2str(size(wspolrzedne_xy, 1)), ')']);
subplot(1, 3, 2);
wynik = labeloverlay(uint8(mat2gray(img_po)*255), maska_koncowa, 'Colormap', 'autumn', 'Transparency', 0.4);
imshow(wynik);
title(['Wynik segmentacji (Dice: ', num2str(round(wynik_dice, 2)), ')']);
subplot(1, 3, 3);
nakladka_ekspercka = labeloverlay(uint8(mat2gray(img_po)*255), referencja, 'Colormap', 'spring', 'Transparency', 0.4);
imshow(nakladka_ekspercka);
title('Segmentacja ekspercka');