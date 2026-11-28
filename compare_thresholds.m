%% compare_thresholds.m
% Compares two bubble detectors on the same bubble candidates:
%   A) one global threshold
%   B) KDE density-adaptive threshold
% Rendering and masked metrics adapted from IMPACT-L/ULMThresholdAnalysis
% (Gharamaleki et al., SPIE Medical Imaging 2026).
% Run after filter.m and bubble_detection.m.

clear; close all;

% Parameters
up = 10;             % rendering upsampling factor (repo uses 10)
denseFraction = 0.5; % top fraction of KDE values counted as "dense"

% Load candidates
S = load('bubble_candidates_preview.mat', 'candidateTable', 'xaxis', 'zaxis');
C = S.candidateTable;  xaxis = S.xaxis;  zaxis = S.zaxis;
fprintf('%d candidates over %d frames\n', height(C), max(C.Frame));

% Detectors
keepA   = detectGlobal(C);
keepB   = detectAdaptive(C, xaxis, zaxis);
keepRef = detectReference(C);

detA   = toRepoFormat(C(keepA, :));
detB   = toRepoFormat(C(keepB, :));
detRef = toRepoFormat(C(keepRef, :));
fprintf('Kept: A = %d, B = %d, reference = %d\n', ...
    size(detA,1), size(detB,1), size(detRef,1));

% Render ULM images
imgA   = render_density(detA,   xaxis, zaxis, up);
imgB   = render_density(detB,   xaxis, zaxis, up);
imgRef = render_density(detRef, xaxis, zaxis, up);

% Dense / sparse regions (from the reference detections)
density = compute_kde_map(C(keepA, :), xaxis, zaxis);
hasBubbles = density > 0.01 * max(density(:));   % ignore empty background
thr = median(density(hasBubbles));
denseMask  = imresize(density > thr, up, 'nearest');
sparseMask = imresize(hasBubbles & density <= thr, up, 'nearest');

% Score each method in each region
names   = {'A: global', 'B: adaptive'};
images  = {imgA, imgB};
regions = {'Dense', 'Sparse'};
masks   = {denseMask, sparseMask};

rows = {};
for m = 1:numel(images)
    for r = 1:numel(regions)
        rows(end+1, :) = {names{m}, regions{r}, ...
            calculate_ssim_mask(imgRef, images{m}, masks{r}), ...
            calculate_dice_mask(imgRef, images{m}, masks{r}), ...
            calculate_psnr_mask(imgRef, images{m}, masks{r})};
    end
end
results = cell2table(rows, 'VariableNames', {'Method','Region','SSIM','Dice','PSNR'});
disp(results);

% Figures
xr = xaxis([1 end]) * 1e3;  zr = zaxis([1 end]) * 1e3;
figure('Name', 'ULM comparison');
tiledlayout(1, 4);
nexttile; imagesc(xr, zr, imgRef); axis image; title('Reference');
nexttile; imagesc(xr, zr, imgA);   axis image; title('A: global');
nexttile; imagesc(xr, zr, imgB);   axis image; title('B: adaptive');
nexttile; imagesc(xr, zr, hasBubbles + (density > thr)); axis image; title('Dense regions');
colormap hot;

% ================= Core Functions =================

function keep = detectGlobal(C)
    k = 3 * 1.4826;                             % 1.4826 estimates the standard deviation of a Gaussian, 3 is adjustable
    noise = median(C.Score);
    spread = k * median(abs(C.Score - noise));
    singleCutOff = noise + spread;              % anything less than the median + an adjustable spread is filtered out
    keep = C.Score;
    keep = keep > singleCutOff;
end

function keep = detectAdaptive(C, xaxis, zaxis)
    noise = median(C.Score);
    spread = 1.4826 * median(abs(C.Score - noise));         % same spread as detectGlobal
    
    % Pass 1: loose cutoff, just to find where bubbles are
    firstCutOff = noise + 2 * spread;                       % 2 is adjustable, but should remain low
    D = C(C.Score > firstCutOff, :);
    
    % Density map from those first-pass bubbles
    density = compute_kde_map(D, xaxis, zaxis);
    isDense = density > 0.5 * max(density(:));              % true = busy area, false = quiet area
    
    % Two cutoffs: easy in dense areas, strict in sparse ones
    denseCutOff  = noise + 3 * spread;                     % 3 is adjustable, should be low to keep bubbles is dense regions
    sparseCutOff = noise + 6 * spread;                     % 6 is adjustable, should be high to cut off stray bubbles in sparse regions (probably noise)
    
    % Is each candidate sitting in a dense pixel?
    keep = false(height(C), 1);
    for i = 1:height(C)
        if isDense(C.PixelRow(i), C.PixelColumn(i))
            keep(i) = C.Score(i) > denseCutOff;
        else
            keep(i) = C.Score(i) > sparseCutOff;
        end
    end
end

function keep = detectReference(C)
    noise = median(C.Score);
    spread = 1.4826 * median(abs(C.Score - noise));
    refCutOff = noise + 8 * spread;                        % 8 is large: only confident bubbles remain
    keep = C.Score > refCutOff;
end

function density = compute_kde_map(D, xaxis, zaxis)
    sigma = 3;                                                                          % adjustable parameter
    counts = accumarray([D.PixelRow, D.PixelColumn], 1, [numel(zaxis), numel(xaxis)]);  % Get a grip of all the pixels with a candidate bubble
    density = imgaussfilt(counts, sigma);                                               % blur the grid to have the bubbles overlap
end

% ================= Helper Functions =================

function P = toRepoFormat(D)
    % Repo layout: [frame, id, x, 0, z, 0]
    n = height(D);
    P = [D.Frame, (1:n)', D.X_m, zeros(n,1), D.Z_m, zeros(n,1)];
end

function img = render_density(P, xaxis, zaxis, up)
    % Same idea as the repo's compute_gt_density_map, on our grid:
    % each detection adds a small Gaussian on an up-times finer grid.
    dx = xaxis(2) - xaxis(1);  dz = zaxis(2) - zaxis(1);
    nx = numel(xaxis) * up;    nz = numel(zaxis) * up;
    ix = floor((P(:,3) - (xaxis(1) - dx/2)) / (dx/up)) + 1;
    iz = floor((P(:,5) - (zaxis(1) - dz/2)) / (dz/up)) + 1;
    ok = ix >= 1 & ix <= nx & iz >= 1 & iz <= nz;
    img = accumarray([iz(ok) ix(ok)], 1, [nz nx]);
    img = imgaussfilt(img, up / 2);
end

% ---- Copied from the repo's main script ----
function ssim_value = calculate_ssim_mask(gt, mod, mask)
    ssim_value = ssim(mod(mask), gt(mask));
end

function dice_coeff = calculate_dice_mask(gt, mod, mask)
    binary_gt  = (gt  > 0.0) & mask;
    binary_mod = (mod > 0.0) & mask;
    intersection = sum(binary_gt(:) & binary_mod(:));
    union = sum(binary_gt(:)) + sum(binary_mod(:));
    dice_coeff = 2 * intersection / union;
end

function psnr_value = calculate_psnr_mask(gt, mod, mask)
    g = gt(mask);  m = mod(mask);
    mse_value = mean((g(:) - m(:)).^2);
    psnr_value = 10 * log10(max(g(:))^2 / mse_value);
end