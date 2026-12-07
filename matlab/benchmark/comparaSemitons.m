function T = comparaSemitons(secos, arqCsv)
% comparaSemitons  Compara, em todos os semitons que tiverem render
% externo, os nossos algoritmos com os renders de benchmark/externos/,
% usando gravações reais (amostras do repositório e gravações ao vivo).
% Complementa o rodaBenchmark, que nas gravações só usa o semitom de cada
% caso (ex.: A_natural em -5).
%
%   T = comparaSemitons()                 todos os secos encontrados
%   T = comparaSemitons({'A_natural'})    só alguns
%   T = comparaSemitons(secos, arqCsv)    grava também um CSV
%
% Afinação (erro, p95, GPE) só é calculada nos secos monofônicos; secos
% com '_poli', 'duas_notas', 'strumming' ou 'acordes' no nome contam como
% polifônicos (NaN nessas colunas).

    aqui = fileparts(mfilename('fullpath'));
    addpath(fullfile(aqui, '..')); addpath(aqui);
    fs = 44100; B = 64;
    algs = {
        'PV_N1024_Ha256', @(x, s) pvProcessaSinal(x, pvInit(1024, 256, B, s, false))
        'PV_N1024_Ha128', @(x, s) pvProcessaSinal(x, pvInit(1024, 128, B, s, false))
    };
    pastaExt  = fullfile(aqui, 'externos');
    pastaAmos = fullfile(aqui, '..', '..', 'audio_samples');
    pastaGrav = fullfile(aqui, 'gravacoes');

    if nargin < 1 || isempty(secos)
        d = [dir(fullfile(pastaAmos, '*.wav')); dir(fullfile(pastaGrav, '*_seco.wav'))];
        secos = {};
        for k = 1:numel(d)
            nm = regexprep(d(k).name, '(_seco)?\.wav$', '');
            if ~isempty(procuraExternos(pastaExt, nm)), secos{end+1} = nm; end %#ok<AGROW>
        end
        secos = unique(secos);
    end

    T = struct('sinal', {}, 'poli', {}, 's', {}, 'alg', {}, 'erro', {}, 'p95', {}, ...
               'gpe', {}, 'transp', {}, 'sim', {}, 'color', {}, 'dTNR', {}, ...
               'dFlut', {}, 'dAtaq', {}, 'ganho', {});
    lat = containers.Map();
    for c = 1:numel(secos)
        nm = secos{c};
        arq = fullfile(pastaAmos, [nm '.wav']);
        if ~exist(arq, 'file'), arq = fullfile(pastaGrav, [nm '_seco.wav']); end
        x = mean(audioread(arq), 2);
        poli = ~isempty(regexp(nm, '_poli|duas_notas|strumming|acordes', 'once'));
        ext = procuraExternos(pastaExt, nm);
        for e = 1:numel(ext)
            s = ext(e).s;
            saidas = {};
            for a = 1:size(algs, 1)
                ch = sprintf('%d|%d', a, s);
                if ~isKey(lat, ch), lat(ch) = latenciaAlgoritmo(algs{a, 2}, fs, s); end
                saidas(end+1, :) = {algs{a, 1}, algs{a, 2}(x, s), lat(ch)}; %#ok<AGROW>
            end
            y = mean(audioread(ext(e).arq), 2);
            saidas(end+1, :) = {ext(e).tag, y, estimaAtraso(x, y, fs)}; %#ok<AGROW>
            for q = 1:size(saidas, 1)
                m = metricasPitchShift(x, saidas{q, 2}, fs, s, struct('atraso', saidas{q, 3}));
                if poli, [m.erroMedCents, m.erroAbsP95, m.gpe] = deal(NaN); end
                T(end+1) = struct('sinal', nm, 'poli', poli, 's', s, 'alg', saidas{q, 1}, ...
                    'erro', m.erroMedCents, 'p95', m.erroAbsP95, 'gpe', m.gpe, ...
                    'transp', m.erroTranspCents, 'sim', m.simEspectral, 'color', m.coloracaoDb, ...
                    'dTNR', m.dTonalRuidoDb, 'dFlut', m.dFlutuacaoDb, 'dAtaq', m.dAtaqueMs, ...
                    'ganho', m.ganhoDb); %#ok<AGROW>
                fprintf('%-28s %+3d %-15s erro %6.1f p95 %5.1f gpe %4.2f transp %5.1f sim %4.2f dTNR %5.1f dAtaq %5.1f ganho %5.1f\n', ...
                        nm, s, saidas{q, 1}, m.erroMedCents, m.erroAbsP95, m.gpe, m.erroTranspCents, ...
                        m.simEspectral, m.dTonalRuidoDb, m.dAtaqueMs, m.ganhoDb);
            end
        end
    end

    if nargin >= 2 && ~isempty(arqCsv)
        fid = fopen(arqCsv, 'w');
        fprintf(fid, 'sinal,poli,semitons,algoritmo,erro_mediano_cents,erro_abs_p95_cents,gpe,transp_erro_cents,sim_espectral,coloracao_dB,d_tonal_ruido_dB,d_flutuacao_dB,d_ataque_ms,ganho_dB\n');
        for k = 1:numel(T)
            t = T(k);
            fprintf(fid, '%s,%d,%d,%s,%.2f,%.2f,%.3f,%.2f,%.3f,%.2f,%.2f,%.2f,%.1f,%.2f\n', t.sinal, t.poli, ...
                    t.s, t.alg, t.erro, t.p95, t.gpe, t.transp, t.sim, t.color, t.dTNR, t.dFlut, t.dAtaq, t.ganho);
        end
        fclose(fid);
    end
end
