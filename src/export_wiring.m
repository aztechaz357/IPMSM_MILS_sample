function export_wiring(outfile)
%EXPORT_WIRING  MILS.slx の全結線(配線)を wiring_data.m に書き出す。
%   GUI 上で配線を変更した場合に、その結線情報を .m(データ)として記録し、
%   build_mils が再生成できるようにする「逆方向(構造)」スクリプト。
%
%   export_wiring            % src/wiring_data.m へ書き出し（既定）
%   export_wiring(outfile)   % 指定ファイルへ書き出し
%
%   出力フォーマット(各行): {親システム(相対), 源ブロック, 源ポート番号,
%                            先ブロック, 先ポート種別, 先ポート番号}
%
%   ※ ブロック名に '/' を含む場合は未対応(このモデルでは使用していない)。

    here = fileparts(mfilename('fullpath'));
    proj = fileparts(here);
    if nargin < 1 || isempty(outfile)
        outfile = fullfile(here, 'wiring_data.m');
    end

    mdl = 'MILS';
    if ~any(strcmp(find_system('SearchDepth', 0, 'type', 'block_diagram'), mdl))
        load_system(fullfile(proj, 'models', [mdl '.slx']));
    end

    % 入力側ポートの種別(PortHandles フィールド名 -> 記録する種別名)
    inCats = {'Inport','inport'; 'Trigger','trigger'; 'Enable','enable'; ...
              'Ifaction','ifaction'; 'Reset','reset'};

    blocks = find_system(mdl, 'Type', 'block');
    recs = cell(0, 6);
    for i = 1:numel(blocks)
        blk = blocks{i};
        ph = get_param(blk, 'PortHandles');
        sysFull = get_param(blk, 'Parent');
        sysRel  = regexprep(sysFull, ['^' mdl '(/|$)'], '');
        dstName = get_param(blk, 'Name');
        for c = 1:size(inCats, 1)
            field = inCats{c,1}; tname = inCats{c,2};
            if ~isfield(ph, field); continue; end
            ports = ph.(field);
            for k = 1:numel(ports)
                h = ports(k);
                if h < 0; continue; end
                l = get_param(h, 'Line');
                if l < 0; continue; end
                sh = get_param(l, 'SrcPortHandle');
                if sh < 0; continue; end
                srcName = get_param(get_param(sh, 'Parent'), 'Name');
                srcNum  = get_param(sh, 'PortNumber');
                recs(end+1, :) = {sysRel, srcName, srcNum, dstName, tname, k}; %#ok<AGROW>
            end
        end
    end

    writeWiringFile(outfile, recs);
    fprintf('%d 本の結線を書き出しました: %s\n', size(recs,1), outfile);
end

function writeWiringFile(outfile, recs)
    fid = fopen(outfile, 'w', 'n', 'UTF-8');
    if fid < 0; error('ファイルを書き込めません: %s', outfile); end
    cleaner = onCleanup(@() fclose(fid));
    fprintf(fid, 'function w = wiring_data()\n');
    fprintf(fid, '%% WIRING_DATA  MILS.slx の全結線(自動生成: export_wiring)。\n');
    fprintf(fid, '%%   各行: {親システム(相対), 源ブロック, 源ポート番号, 先ブロック, 先ポート種別, 先ポート番号}\n');
    fprintf(fid, '%%   build_mils がこれを読み込んで配線を再生成する。GUIで配線変更後は export_wiring で更新する。\n');
    fprintf(fid, 'w = {\n');
    for r = 1:size(recs, 1)
        fprintf(fid, '    %s, %s, %d, %s, %s, %d\n', ...
            q(recs{r,1}), q(recs{r,2}), recs{r,3}, q(recs{r,4}), q(recs{r,5}), recs{r,6});
    end
    fprintf(fid, '};\nend\n');
end

function s = q(str)
    s = ['''' strrep(str, '''', '''''') ''''];
end
