function obraz_wy = przygotowywanie_zdjecia(obraz_we)
img = double(obraz_we);
img = mat2gray(img);
obraz_wy = medfilt2(img, [3 3]); %filt medianowy
end