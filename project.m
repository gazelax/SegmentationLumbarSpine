%% Inicjalizacja
clc; clear; close all;

%% Wybór obrazu
nrpliku = 33; % od 1 do 40
folderPath = 'data/Images/';
nazwa_pliku = [int2str(nrpliku), '.png'];
sciezka_do_pliku = [folderPath, nazwa_pliku];

% Wczytanie obrazu
img = imread(sciezka_do_pliku);
if size(img, 3) == 3   
    img = rgb2gray(img); % konwersja na odcienie szarosci
end
img = double(img); 
[w, k] = size(img); 

%% Wybór punktu startowego przez użytkownika
figure;
imshow(img, []);
title('Kliknij na wybrany krąg');
[x, y] = ginput(1); 
kolumna = round(x);
wiersz = round(y);
close; 

%% Segmentacja
[maska_koncowa, tolerancja] = segment_vertebra(img, kolumna, wiersz);
disp(['Dobrana tolerancja: ', num2str(tolerancja)]);

%% Wczytanie i przygotowanie maski eksperckiej
sciezka_maski = ['data/Masks/', nazwa_pliku];
maska_ekspercka = imread(sciezka_maski);
if size(maska_ekspercka, 3) == 3
    maska_ekspercka = maska_ekspercka(:, :, 1); % bierzemy pierwszy kanal z etykietami
end

% Odczytanie dokladnej etykiety (numeru klasy) kliknietego kregu
etykieta_kregu = maska_ekspercka(wiersz, kolumna);

if etykieta_kregu == 0
    warning('Kliknieto w tlo na masce eksperckiej!');
    kreg_uzytkownika = false(size(maska_ekspercka));
else
    % Wyciecie wylacznie tego konkretnego kregu
    kreg_uzytkownika = (maska_ekspercka == etykieta_kregu);
    kreg_uzytkownika = bwselect(kreg_uzytkownika, kolumna, wiersz, 4);
end
% Ocena jakosci
wynik_dice = dice(maska_koncowa, kreg_uzytkownika);
disp(['Wskaznik Dice: ', num2str(wynik_dice)]);

%% Wizualizacja wyników
figure;
subplot(1,3,1);
imshow(maska_koncowa);
title('Maska po morfologii');

subplot(1,3,2);
nakladka_twoja = labeloverlay(uint8(img), maska_koncowa, 'Colormap', 'autumn', 'Transparency', 0.4);
imshow(nakladka_twoja);
title(['Twoja segmentacja (Dice: ', num2str(round(wynik_dice, 2)), ')']);

subplot(1,3,3);
nakladka_ekspercka = labeloverlay(uint8(img), kreg_uzytkownika, 'Colormap', 'spring', 'Transparency', 0.4);
imshow(nakladka_ekspercka);
title('Segmentacja ekspercka');