function [maska_kregu, tolerancja] = segment_vertebra(obraz, klikniety_x, klikniety_y, skala_tolerancji, bariera)
if nargin < 4, skala_tolerancji = 1.0; end
if nargin < 5, bariera = false(size(obraz)); end
[wysokosc, szerokosc] = size(obraz);
klikniety_x = round(klikniety_x);
klikniety_y = round(klikniety_y);
% Wyliczenie tolerancji jasnosci z otoczenia 5x5 i suwaka
promien_otoczenia = 6;
wycinek_otoczenia = obraz(max(1, klikniety_y - promien_otoczenia):min(wysokosc, klikniety_y + promien_otoczenia), ...
    max(1, klikniety_x - promien_otoczenia):min(szerokosc, klikniety_x + promien_otoczenia));
tolerancja = max(3.2 * std(wycinek_otoczenia(:)), 0.03) * skala_tolerancji;
% Wzmocnienie krawedzi zeby maska nie rozlala sie w dysk
gradient_obrazu = imgradient(obraz);
gradient_znormalizowany = min(1, gradient_obrazu / max(prctile(gradient_obrazu(:), 95), 0.0001));
obraz_krawedzie = obraz - 0.1 * gradient_znormalizowany;
% Kwadrat roboczy zalezny od wysokosci zdjecia
promien_obszaru = round(0.2 * wysokosc);
obszar_roboczy = false(wysokosc, szerokosc);
obszar_roboczy(max(1, klikniety_y - promien_obszaru):min(wysokosc, klikniety_y + promien_obszaru), ...
    max(1, klikniety_x - promien_obszaru):min(szerokosc, klikniety_x + promien_obszaru)) = true;
% Rozrost z automatycznym zawezaniem jak maska wylewa sie poza okno robocze
% for proba = 1:4
%     pelna = grayconnected(obraz_krawedzie, klikniety_y, klikniety_x, tolerancja);
%     maska = pelna & obszar_roboczy;
%     if sum(pelna(:)) <= 1.2 * sum(maska(:))
%         break
%     end;
%     tolerancja = tolerancja * 0.72;
% end
maska = grayconnected(obraz_krawedzie, klikniety_y, klikniety_x, tolerancja) & obszar_roboczy & ~bariera;
% Wypelnienie dziur i odciecie wyrostkow
maska = imfill(maska, 'holes');
element_otwierajacy = strel('disk', 4);
maska = imopen(maska, element_otwierajacy);
% Zostawiamy tylko klikniety krag
maska_kregu = bwselect(maska, klikniety_x, klikniety_y);
if ~any(maska_kregu(:)) && any(maska(:))
    maska_kregu = bwareafilt(maska, 1);
end
% Domkniecie wzerow i lekkie poszerzenie w trybie calego kregoslupa
if any(bariera(:)) && any(maska_kregu(:))
    maska_kregu = imdilate(imfill(imclose(maska_kregu, strel('disk', 6)), 'holes'), strel('disk', 1)) & ~bariera;
    if maska_kregu(klikniety_y, klikniety_x)
        maska_kregu = bwselect(maska_kregu, klikniety_x, klikniety_y);
    end
end
end