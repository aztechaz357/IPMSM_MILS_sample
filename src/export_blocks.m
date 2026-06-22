function export_blocks(outdir)
%EXPORT_BLOCKS  MILS.slx 内の MATLAB Function ブロックのコードを .m へ書き戻す。
%   GUI 上で編集したブロックのコードを src/blocks/*.m に記録し、build_mils との
%   往復（.m → .slx → .m）を可能にする「逆方向」スクリプト。
%
%   export_blocks            % src/blocks/ へ書き出し（既定）
%   export_blocks(outdir)    % 指定フォルダへ書き出し
%
%   書き出し先ファイル名は各ブロックの「関数名」(例 inverter.m) になる。
%   これは build_mils.m が読み込むファイル名と一致するため、そのまま再ビルドできる。
%
%   ※ 書き戻せるのは MATLAB Function ブロックの「コード」のみ。
%      ブロックの追加・削除・配線・位置などの構造変更は build_mils.m 側で管理すること。

    here = fileparts(mfilename('fullpath'));
    proj = fileparts(here);
    if nargin < 1 || isempty(outdir)
        outdir = fullfile(here, 'blocks');
    end
    if ~exist(outdir, 'dir'); mkdir(outdir); end

    mdl = 'MILS';
    if ~any(strcmp(find_system('SearchDepth', 0, 'type', 'block_diagram'), mdl))
        load_system(fullfile(proj, 'models', [mdl '.slx']));
    end

    rt = sfroot;
    charts = rt.find('-isa', 'Stateflow.EMChart');

    n = 0;
    for i = 1:numel(charts)
        p = charts(i).Path;
        if isempty(regexp(p, ['^' mdl '/'], 'once')); continue; end   % 当該モデルのみ
        code = charts(i).Script;
        nm = fcnNameFromCode(code);
        if isempty(nm)
            warning('関数名を判定できませんでした（スキップ）: %s', p);
            continue;
        end
        f = fullfile(outdir, [nm '.m']);
        writeText(f, code);
        fprintf('  %-22s <- %s\n', [nm '.m'], p);
        n = n + 1;
    end
    fprintf('%d 個の Function ブロックのコードを書き出しました: %s\n', n, outdir);
end

function nm = fcnNameFromCode(code)
    % 関数定義行から関数名を取り出す（出力あり/なし両対応）
    t = regexp(code, 'function\s+(?:\[[^\]]*\]|[A-Za-z]\w*)\s*=\s*([A-Za-z]\w*)\s*\(', 'tokens', 'once');
    if isempty(t)
        t = regexp(code, 'function\s+([A-Za-z]\w*)\s*\(', 'tokens', 'once');
    end
    if isempty(t)
        nm = '';
    else
        nm = t{1};
    end
end

function writeText(f, code)
    % 改行を変換せずそのまま（LF）書き出す
    if isempty(code); code = ''; end
    if ~endsWith(code, newline); code = [code newline]; end
    fid = fopen(f, 'w');
    if fid < 0; error('ファイルを書き込めません: %s', f); end
    cleaner = onCleanup(@() fclose(fid));
    fwrite(fid, code, 'char');
end
