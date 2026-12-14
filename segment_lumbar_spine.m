function [maska_kregoslupa, punkty_kregow] = segment_lumbar_spine(obraz, klikniety_x, klikniety_y, skala_tolerancji)
if nargin < 4, skala_tolerancji = 1.0; end % domyslna skala jak nie podano suwaka
[wysokosc, szerokosc] = size(obraz);
klikniety_x = round(klikniety_x);
klikniety_y = round(klikniety_y);
maska_kregoslupa = false(wysokosc, szerokosc);
punkty_kregow = [klikniety_x, klikniety_y];
% Normalizacja, poprawa kontrastu i odszumianie
obraz_norm = medfilt2(imadjust(mat2gray(obraz)), [5 5]);
% Przyciemnienie krawedzi do zapasowego rozrostu zeby nie wlewalo sie w dysk
obraz_krawedzie = obraz_norm - 0.10 * mat2gray(imgradient(obraz_norm));
dysk_domykajacy = strel('disk', 6);
% Segmentacja kliknietego kregu jako wzorca
pierwszy_krag = segmentuj_jeden_krag(obraz, obraz_krawedzie, klikniety_x, klikniety_y, ...
    0.004 * wysokosc * szerokosc, 0.05 * wysokosc * szerokosc, 0.10 * skala_tolerancji, ...
    dysk_domykajacy, false(wysokosc, szerokosc), skala_tolerancji);
if ~any(pierwszy_krag(:)), return; end
maska_kregoslupa = pierwszy_krag;
% Parametry wzorcowe z pierwszego kregu
cechy_wzor = regionprops(pierwszy_krag, 'Area', 'Centroid', 'BoundingBox');
pole_wzor = cechy_wzor(1).Area;
szer_wzor = cechy_wzor(1).BoundingBox(3);
wys_wzor = cechy_wzor(1).BoundingBox(4);
% Przejscie w gore (-1) i w dol (+1) wzdluz kregoslupa
for kierunek = [-1, 1]
    aktualny_x = cechy_wzor(1).Centroid(1);
    aktualny_y = cechy_wzor(1).Centroid(2);
    pole_lok = pole_wzor;
    szer_lok = szer_wzor;
    wys_lok = wys_wzor;
    krok_x = 0;
    krok_y = kierunek * 1.25 * wys_lok; % przeskok przez dysk
    ma_wektor = false;
    jasnosc = median(obraz_norm(pierwszy_krag));
    rozrzut = max(0.03, std(obraz_norm(pierwszy_krag)));
    for numer_kroku = 1:7 % max kregow w jedna strone
        cel_x = round(aktualny_x + krok_x);
        cel_y = round(aktualny_y + krok_y);
        % Obsluga ucietego kregu przy krawedzi zdjecia
        if kierunek == -1 && cel_y < 1 && aktualny_y > 0.7 * wys_lok
            cel_y = 5;
        elseif kierunek == 1 && cel_y > wysokosc && (wysokosc - aktualny_y) > 0.7 * wys_lok
            cel_y = wysokosc - 5;
        end
        if cel_y < 1 || cel_y > wysokosc || cel_x < 1 || cel_x > szerokosc, break; end
        mnoznik_x = 0.65;
        if ~ma_wektor, mnoznik_x = 0.85; end % szersze okno na pierwszym kroku
        % Odstep od starych kregow zeby sie nie kleily
        bariera = imdilate(maska_kregoslupa, strel('disk', 1));
        % Szukanie punktu startowego w kolejnym kregu
        [nowy_x, nowy_y, znaleziono] = znajdz_punkt_startowy(obraz_norm, bariera, cel_x, cel_y, ...
            mnoznik_x * szer_lok, 0.40 * wys_lok, jasnosc, rozrzut * skala_tolerancji, pole_lok);
        if ~znaleziono
            [nowy_x, nowy_y, znaleziono] = znajdz_punkt_startowy(obraz_norm, bariera, cel_x, cel_y, ...
                1.30 * szer_lok, 0.55 * wys_lok, jasnosc, rozrzut * 1.3 * skala_tolerancji, pole_lok);
        end
        if ~znaleziono, break; end
        % Segmentacja kolejnego kregu
        tolerancja = min(0.25, max(0.03, 2.0 * rozrzut * skala_tolerancji));
        nowy_krag = segmentuj_jeden_krag(obraz, obraz_krawedzie, nowy_x, nowy_y, ...
            0.25 * pole_lok, 1.8 * pole_lok, tolerancja, dysk_domykajacy, bariera, skala_tolerancji);
        if sum(nowy_krag(:)) < 0.15 * pole_lok || sum(nowy_krag(:)) > 2.0 * pole_lok
            break;
        end
        cechy_nowego = regionprops(nowy_krag, 'Area', 'Centroid', 'BoundingBox', 'Solidity');
        ramka = cechy_nowego(1).BoundingBox;
        % Jak krag wyszedl za wysoki to zawezamy prog (przeciek w dysk)
        if ramka(4) > 1.32 * wys_lok
            krag_ciasny = segmentuj_jeden_krag(obraz, obraz_krawedzie, nowy_x, nowy_y, ...
                0.25 * pole_lok, 1.8 * pole_lok, 0.65 * tolerancja, dysk_domykajacy, bariera, 0.65 * skala_tolerancji);
            if sum(krag_ciasny(:)) >= 0.20 * pole_lok
                cechy_ciasne = regionprops(krag_ciasny, 'Area', 'Centroid', 'BoundingBox', 'Solidity');
                if cechy_ciasne(1).BoundingBox(4) < ramka(4)
                    nowy_krag = krag_ciasny;
                    cechy_nowego = cechy_ciasne;
                    ramka = cechy_nowego(1).BoundingBox;
                end
            end
        end
        % Odrzucenie poszarpanych i podluznych tkanek spoza kregoslupa
        przy_krawedzi = (ramka(2) <= 3) || (ramka(2) + ramka(4) >= wysokosc - 3);
        proporcje = ramka(4) / max(ramka(3), 1);
        if cechy_nowego(1).Solidity < 0.72 || proporcje > 1.45 || (~przy_krawedzi && proporcje < 0.40)
            break;
        end
        % Sprawdzenie czy nowy krag nie klei sie za mocno do poprzedniego
        styk_maska = imdilate(nowy_krag, strel('disk', 1)) & bariera;
        obwod_maska = bwperim(nowy_krag);
        if (sum(styk_maska(:)) / max(sum(obwod_maska(:)), 1)) > 0.25
            break;
        end
        srodek_x = cechy_nowego(1).Centroid(1);
        srodek_y = cechy_nowego(1).Centroid(2);
        krok_x_nowy = srodek_x - aktualny_x;
        krok_y_nowy = srodek_y - aktualny_y;
        % Odrzucenie skoku w bok albo cofania
        if (krok_y_nowy * kierunek) < 0.35 * wys_lok || abs(krok_x_nowy) > 1.2 * abs(krok_y_nowy)
            break;
        end
        maska_kregoslupa = maska_kregoslupa | nowy_krag;
        punkty_kregow = [punkty_kregow; nowy_x, nowy_y];
        % Aktualizacja wektora krzywizny (srednia wazona)
        if ma_wektor
            krok_x = 0.7 * krok_x_nowy + 0.3 * krok_x;
            krok_y = 0.7 * krok_y_nowy + 0.3 * krok_y;
        else
            krok_x = krok_x_nowy;
            krok_y = krok_y_nowy;
            ma_wektor = true;
        end
        dlugosc_kroku = sqrt(krok_x^2 + krok_y^2);
        dlugosc_cel = min(1.6 * wys_lok, max(0.95 * wys_lok, dlugosc_kroku));
        if dlugosc_kroku > 0
            krok_x = krok_x * (dlugosc_cel / dlugosc_kroku);
            krok_y = krok_y * (dlugosc_cel / dlugosc_kroku);
        end
        aktualny_x = srodek_x;
        aktualny_y = srodek_y;
        % Aktualizacja rozmiaru i jasnosci na kolejny krok
        pole_lok = 0.7 * pole_lok + 0.3 * cechy_nowego(1).Area;
        szer_lok = 0.7 * szer_lok + 0.3 * ramka(3);
        wys_lok = 0.7 * wys_lok + 0.3 * ramka(4);
        jasnosc = 0.7 * median(obraz_norm(nowy_krag)) + 0.3 * jasnosc;
        rozrzut = max(0.03, std(obraz_norm(nowy_krag)));
    end
end
end
% Szukanie punktu startowego w oknie roboczym kolejnego kregu
function [nowy_x, nowy_y, znaleziono] = znajdz_punkt_startowy(obraz_norm, maska_zajeta, cel_x, cel_y, pol_x, pol_y, jasnosc, rozrzut, pole_lok)
nowy_x = cel_x;
nowy_y = cel_y;
znaleziono = false;
[wysokosc, szerokosc] = size(obraz_norm);
x1 = max(1, round(cel_x - pol_x));
x2 = min(szerokosc, round(cel_x + pol_x));
y1 = max(1, round(cel_y - pol_y));
y2 = min(wysokosc, round(cel_y + pol_y));
tol_okno = min(0.24, max(0.10, 2.5 * rozrzut));
kandydaci = (abs(obraz_norm(y1:y2, x1:x2) - jasnosc) < tol_okno) & ~maska_zajeta(y1:y2, x1:x2);
kandydaci = bwareaopen(kandydaci, max(15, round(0.05 * pole_lok))); % wywalenie kropek szumu
if ~any(kandydaci(:)), return; end
% Wybor plamy najblizej przewidywanego srodka
[etykiety, ile_obiektow] = bwlabel(kandydaci);
cechy_kand = regionprops(etykiety, 'Centroid');
srodek_okna_x = cel_x - x1 + 1;
srodek_okna_y = cel_y - y1 + 1;
najlepszy_idx = 1;
min_dystans = inf;
for k = 1:ile_obiektow
    dystans = sqrt((cechy_kand(k).Centroid(1) - srodek_okna_x)^2 + (cechy_kand(k).Centroid(2) - srodek_okna_y)^2);
    if dystans < min_dystans
        min_dystans = dystans;
        najlepszy_idx = k;
    end
end
% Piksel wewnatrz wybranej plamy najblizej jej srodka ciezkosci
[lokalne_y, lokalne_x] = find(etykiety == najlepszy_idx);
[~, idx_min] = min((lokalne_x - mean(lokalne_x)).^2 + (lokalne_y - mean(lokalne_y)).^2);
nowy_x = x1 + lokalne_x(idx_min) - 1;
nowy_y = y1 + lokalne_y(idx_min) - 1;
znaleziono = true;
end
% Segmentacja jednego kregu + zapasowe grayconnected
function krag = segmentuj_jeden_krag(obraz, obraz_krawedzie, nowy_x, nowy_y, min_pole, max_pole, tolerancja, dysk_domykajacy, bariera, skala_tolerancji)
[krag, ~] = segment_vertebra(obraz, nowy_x, nowy_y, skala_tolerancji);
krag = krag & ~bariera; % zeby nie zlalo z poprzednim kregiem
if krag(nowy_y, nowy_x)
    krag = bwselect(krag, nowy_x, nowy_y);
else
    krag = false(size(obraz_krawedzie));
end
% Zapasowy rozrost gdyby maska wyszla za mala albo wylala sie na tlo
for mnoznik = [1.0, 0.6]
    if sum(krag(:)) >= min_pole && sum(krag(:)) <= max_pole, break; end
    if mnoznik == 0.6 && sum(krag(:)) < min_pole, break; end
    maska_pom = grayconnected(obraz_krawedzie, nowy_y, nowy_x, mnoznik * tolerancja) & ~bariera;
    maska_pom = imopen(imfill(maska_pom, 'holes'), strel('disk', 3)); % odciecie wypustek
    if maska_pom(nowy_y, nowy_x)
        krag = bwselect(maska_pom, nowy_x, nowy_y);
    else
        krag = false(size(obraz_krawedzie));
    end
end
if ~any(krag(:)), return; end
% Domkniecie wzerow i lekkie poszerzenie bez wchodzenia na bariere
krag = imdilate(imfill(imclose(krag, dysk_domykajacy), 'holes'), strel('disk', 1)) & ~bariera;
if krag(nowy_y, nowy_x)
    krag = bwselect(krag, nowy_x, nowy_y);
end
end