function [maska_koncowa, tolerancja] = segment_vertebra(I, x, y)
if size(I, 3) == 3
    I = rgb2gray(I);
end
I = im2double(I);
[wys, szer] = size(I);

% Odszumianie
I_filt = medfilt2(I, [3 3]);

% Tolerancja z otoczenia 11x11
r = 5;
okno = I_filt(max(1, y-r):min(wys, y+r), max(1, x-r):min(szer, x+r));
tolerancja = max(3.2 * std(okno(:)), 0.03);

% Rozrost obszaru
maska = grayconnected(I_filt, y, x, tolerancja);

% Wyciecie obszaru roboczego zaleznie od rozmiaru zdjecia
promien = round(0.18 * wys);
maska_lokalna = false(wys, szer);
maska_lokalna(max(1, y-promien):min(wys, y+promien), ...
    max(1, x-promien):min(szer, x+promien)) = true;
maska = maska & maska_lokalna;

% Wypelnienie dziur i odciecie wyrostkow
maska = imfill(maska, 'holes');
dysk = strel('disk', 4);
maska = imopen(maska, dysk);

% Zostawiamy tylko klikniety kreg
maska_koncowa = bwselect(maska, x, y);
if ~any(maska_koncowa(:)) && any(maska(:))
    maska_koncowa = bwareafilt(maska, 1);
end
end