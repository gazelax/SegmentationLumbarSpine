%% Inicjalizacja
clc; clear; close all;

%% Wybór obrazu
nrpliku = 17; %1,3,7,17,32 lub 48
folderPath = 'data/Images/';
nazwa_pliku = [int2str(nrpliku), '.png'];
sciezka_do_pliku = [folderPath, nazwa_pliku];
% Wczytanie danych obraz
img = imread(sciezka_do_pliku);
if size(img, 3) == 3   
    img = rgb2gray(img); %sprawdzanie czy obraz ma 3kanaly rgb, jak tak to konwertuje na szarosci
end
img = double(img); %zamiana typu danych niezbedna do pozniejszych przeliczen
[w, k] = size(img); %pobieranie wymiarow
Jmin = min(min(img)); 
Jmax = max(max(img)); %szukanie najjasniejszego i najciemniejszego piksela na obrazie
%Wyswietlenie obrazu
figure;
imshow(img, []);
title(['Wczytany obraz: ', nazwa_pliku]);
% Wybór punktu startowego przez użytkownika
figure;
imshow(img, []);
title('Kliknij na wybrany krąg');
% Pobranie współrzędnych kliknięcia (x - kolumna, y - wiersz)
[x, y] = ginput(1); 
kolumna = round(x);
wiersz = round(y);
% Zamknięcie okna wyboru po kliknięciu
close; 
tolerancja = 20; %wybranie zakresu tolerancji przylaczanych pikseli
% Dołączanie połączonych pikseli mieszczących się w zadanej tolerancji
maska_wstepna = grayconnected(img, wiersz, kolumna, tolerancja);
% Wypełnianie drobnych dziur wewnątrz wysegmentowanego obszaru
maska_wypelniona = imfill(maska_wstepna, 'holes');
% Wygładzanie krawędzi i wypełnianie ubytków
se = strel('disk', 3); %element wypelniajacy (takie kolko)
maska_koncowa = imclose(maska_wypelniona, se);
% Wczytanie i przygotowanie maski eksperckiej
sciezka_maski = ['data/Masks/', nazwa_pliku];
maska_ekspercka = imread(sciezka_maski);
maska_ekspercka = maska_ekspercka > 0; % czy maska jest binarna
% Wyizolowanie tylko tego kręgu z m. eksper, w który kliknął użytkownik
kreg_uzytkownika = bwselect(maska_ekspercka, kolumna, wiersz, 8);
% Wizualizacja wyników
figure;
% TWyliczona maska
subplot(1,3,1);
imshow(maska_koncowa);
title('Maska po morfologii');
% Segmentacja uzytkownika na obrazie
subplot(1,3,2);
nakladka_twoja = labeloverlay(uint8(img), maska_koncowa, 'Colormap', 'autumn', 'Transparency', 0.4);
imshow(nakladka_twoja);
title('Twoja segmentacja');
% Maska ekspercka nałożona na obraz
subplot(1,3,3);
nakladka_ekspercka = labeloverlay(uint8(img), kreg_uzytkownika, 'Colormap', 'spring', 'Transparency', 0.4);
imshow(nakladka_ekspercka);
title('Segmentacja ekspercka');