function app = gpsr_simulator
%GPSR_SIMULATOR GPSR 路由协议可视化仿真（贪婪转发 + 周界转发）
%   直接运行 gpsr_simulator 打开界面。
%   带输出参数时返回若干句柄，供自动测试使用。

    AREA = 100;                 % 仿真区域边长 (m)
    PICK_DIST = 5;              % 点选节点的最大距离 (m)
    MODE_COLOR = {[0.85 0.1 0.1], [0.1 0.65 0.1]};   % 贪婪=红，周界=绿

    x = []; y = [];
    net = gpsr_network([], [], 1);
    src = 0; dst = 0;
    path = []; hopMode = [];
    state = 'init';             % init / drawing / select_src / select_dst / finished
    dragId = 0;

    %% ---------- 界面 ----------
    fig = uifigure('Name', 'GPSR 协议仿真', 'Position', [60 60 1200 800]);

    pnlTop = uipanel(fig, 'Title', '控制面板', 'Position', [10 720 1180 70]);
    uilabel(pnlTop, 'Position', [10 12 85 25], 'Text', '通信半径 (m):');
    efRange = uieditfield(pnlTop, 'numeric', 'Position', [95 12 45 25], 'Value', 25, ...
        'Limits', [1 150], 'ValueChangedFcn', @(~,~) on_range());
    uilabel(pnlTop, 'Position', [150 12 75 25], 'Text', '随机节点数:');
    efNum = uieditfield(pnlTop, 'numeric', 'Position', [225 12 50 25], 'Value', 50, ...
        'Limits', [2 300], 'RoundFractionalValues', 'on');

    btn.random    = add_button(1, '随机生成', @random_topology, [0.94 0.94 0.94]);
    btn.draw      = add_button(2, '手绘节点', @start_drawing,   [0.9 0.9 0.7]);
    btn.done      = add_button(3, '完成手绘', @finish_drawing,  [0.8 0.9 0.8]);
    btn.greedy    = add_button(4, '贪婪演示', @greedy_demo,     [0.7 0.9 0.7]);
    btn.perimeter = add_button(5, '周界演示', @perimeter_demo,  [0.9 0.7 0.7]);
    btn.reselect  = add_button(6, '重新选点', @reselect,        [0.94 0.94 0.94]);
    btn.perf      = add_button(7, '性能仿真', @run_performance, [0.7 0.7 0.9]);
    btn.clear     = add_button(8, '清空',     @clear_all,       [0.8 0.8 0.8]);

    lblStatus = uilabel(fig, 'Position', [10 680 1180 30], 'FontSize', 14, ...
        'HorizontalAlignment', 'center', 'BackgroundColor', [0.97 0.97 0.97]);

    ax = uiaxes(fig, 'Position', [10 20 780 650]);
    title(ax, 'GPSR 仿真画布（红=贪婪，绿=周界，灰=Gabriel 平面图）');
    xlabel(ax, 'X (m)'); ylabel(ax, 'Y (m)');
    ax.DataAspectRatio = [1 1 1];
    ax.XLim = [0 AREA]; ax.YLim = [0 AREA];
    grid(ax, 'on'); box(ax, 'on'); hold(ax, 'on');
    disableDefaultInteractivity(ax);       % 否则拖动节点时会同时平移坐标轴
    ax.Toolbar.Visible = 'off';

    pnlPerf = uipanel(fig, 'Title', '性能指标', 'Position', [800 20 390 650]);
    axPerf = gobjects(1, 3);
    perfTitle = {'投递率', '平均跳数', '路由空洞率'};
    for iAx = 1:3
        axPerf(iAx) = uiaxes(pnlPerf, 'Position', [10 630-iAx*207 370 200]);
        title(axPerf(iAx), perfTitle{iAx});
        xlabel(axPerf(iAx), '节点数量');
        grid(axPerf(iAx), 'on');
    end

    fig.WindowButtonDownFcn = @(~,~) press(ax.CurrentPoint(1,1), ax.CurrentPoint(1,2));
    fig.WindowButtonMotionFcn = @(~,~) drag(ax.CurrentPoint(1,1), ax.CurrentPoint(1,2));
    fig.WindowButtonUpFcn = @(~,~) release();
    set_status('请选择一种生成方式开始', 'k');

    if nargout > 0
        app = struct('fig', fig, 'btn', btn, 'range', efRange, 'ax', ax, 'axPerf', axPerf, ...
            'press', @press, 'drag', @drag, 'release', @release, 'get', @get_state);
    end

    %% ---------- 按钮回调 ----------
    function b = add_button(k, label, fcn, color)
        b = uibutton(pnlTop, 'push', 'Text', label, 'BackgroundColor', color, ...
            'Position', [290 + (k-1)*110, 10, 100, 30], 'ButtonPushedFcn', @(~,~) fcn());
    end

    function random_topology()
        n = efNum.Value;
        load_topology(AREA*rand(1, n), AREA*rand(1, n), ...
            sprintf('已随机生成 %d 个节点，请点击选择【源节点】', n));
    end

    function greedy_demo()
        n = 10;
        load_topology(linspace(10, 90, n), 50 + (rand(1, n)-0.5)*10, ...
            '贪婪拓扑已生成，请选最左边的节点为源、最右边的为目的');
    end

    function perimeter_demo()
        efRange.Value = 25;                % 该拓扑按 25 m 设计
        load_topology([40 40 40 40 60 80 60 80 80], [80 70 60 50 40 50 20 70 80], ...
            '周界拓扑已生成，请选节点 1 为源、节点 9 为目的（或反过来）');
    end

    function load_topology(newX, newY, message)
        x = newX; y = newY;
        clear_selection();
        state = 'select_src';
        rebuild();
        set_status(message, 'g');
    end

    function start_drawing()
        x = []; y = [];
        clear_selection();
        state = 'drawing';
        rebuild();
        set_status('在画布上点击添加节点，完成后点【完成手绘】', 'b');
    end

    function finish_drawing()
        if ~strcmp(state, 'drawing')
            set_status('当前不在手绘模式', 'k');
        elseif numel(x) < 2
            set_status('至少需要 2 个节点，请继续添加', 'r');
        else
            state = 'select_src';
            set_status('手绘完成，请点击选择【源节点】', 'g');
        end
    end

    function reselect()
        if numel(x) < 2 || strcmp(state, 'drawing')
            set_status('请先生成节点拓扑', 'r');
            return;
        end
        clear_selection();
        state = 'select_src';
        redraw();
        set_status('请点击选择【源节点】', 'g');
    end

    function clear_all()
        x = []; y = [];
        clear_selection();
        state = 'init';
        rebuild();
        for k = 1:3
            cla(axPerf(k));
            legend(axPerf(k), 'off');
        end
        set_status('已清空，请选择生成方式', 'k');
    end

    function on_range()
        rebuild();
    end

    %% ---------- 鼠标交互 ----------
    function press(cx, cy)
        if cx < 0 || cx > AREA || cy < 0 || cy > AREA, return; end
        if strcmp(state, 'drawing')
            if isempty(x) || min(hypot(x-cx, y-cy)) > 0.5    % 忽略重复点击
                x(end+1) = cx; y(end+1) = cy;
                rebuild();
            end
            return;
        end
        if isempty(x), return; end
        [d, id] = min(hypot(x-cx, y-cy));
        if d >= PICK_DIST, return; end
        switch state
            case 'select_src'
                src = id;
                state = 'select_dst';
                redraw();
                set_status('请点击选择【目的节点】', 'r');
            case 'select_dst'
                if id == src, return; end
                dst = id;
                state = 'finished';
                rebuild();
            case 'finished'
                dragId = id;
        end
    end

    function drag(cx, cy)
        if dragId == 0, return; end
        cx = min(max(cx, 0), AREA);
        cy = min(max(cy, 0), AREA);
        others = [1:dragId-1, dragId+1:numel(x)];
        if min(hypot(x(others)-cx, y(others)-cy)) < 1e-3, return; end   % 坐标不能重合
        x(dragId) = cx; y(dragId) = cy;
        rebuild();
        drawnow limitrate;
    end

    function release()
        dragId = 0;
    end

    %% ---------- 路由与绘图 ----------
    function clear_selection()
        src = 0; dst = 0; path = []; hopMode = []; dragId = 0;
    end

    function rebuild()
        net = gpsr_network(x, y, efRange.Value);
        if strcmp(state, 'finished')
            [path, hopMode, info] = gpsr_route(net, src, dst);
            if info.delivered
                set_status(sprintf('送达 | 跳数 %d（贪婪 %d，周界 %d）| 路径 %s', ...
                    numel(hopMode), nnz(hopMode == 0), nnz(hopMode == 1), ...
                    strjoin(string(path), '→')), 'k');
            else
                set_status('路由失败：源节点与目的节点不连通', 'r');
            end
        end
        redraw();
    end

    function redraw()
        cla(ax);
        if isempty(x), return; end

        theta = [linspace(0, 2*pi, 64) NaN]';
        plot(ax, reshape(x + net.range*cos(theta), [], 1), ...
            reshape(y + net.range*sin(theta), [], 1), ':', 'Color', [0.7 0.8 0.95]);

        [a, b] = find(triu(net.planar));
        a = a(:)'; b = b(:)';
        gap = nan(1, numel(a));
        plot(ax, reshape([x(a); x(b); gap], [], 1), reshape([y(a); y(b); gap], [], 1), ...
            '-', 'Color', [0.75 0.75 0.75]);

        for k = 1:numel(hopMode)
            draw_hop(path(k), path(k+1), MODE_COLOR{hopMode(k) + 1});
        end

        plot(ax, x, y, 'o', 'MarkerSize', 6, 'MarkerFaceColor', 'b', 'MarkerEdgeColor', 'b');
        if src, draw_endpoint(src, 's', [0.2 0.8 0.2], '源'); end
        if dst, draw_endpoint(dst, 'd', [1 0.4 0.4], '目的'); end
        text(ax, x + 1.2, y + 1.6, string(1:numel(x)), 'FontSize', 9, ...
            'FontWeight', 'bold', 'Clipping', 'on');
    end

    function draw_endpoint(id, marker, color, label)
        plot(ax, x(id), y(id), marker, 'MarkerSize', 14, 'LineWidth', 2, ...
            'MarkerFaceColor', color, 'MarkerEdgeColor', color*0.6);
        % 标签放在节点左侧；靠近左边界时放右侧
        dx = -3; align = 'right';
        if x(id) < 12, dx = 5; align = 'left'; end
        text(ax, x(id) + dx, y(id), label, 'Color', color*0.6, 'FontSize', 11, ...
            'FontWeight', 'bold', 'HorizontalAlignment', align, 'BackgroundColor', 'w');
    end

    function draw_hop(from, to, color)
        dx = x(to) - x(from); dy = y(to) - y(from);
        len = hypot(dx, dy);
        ux = dx/len; uy = dy/len;
        % 往返经过同一条边时，两个方向各向右偏一点，避免互相遮挡
        off = 0;
        k = find(path(1:end-1) == to & path(2:end) == from, 1);
        if ~isempty(k), off = 0.6; end
        ox = uy*off; oy = -ux*off;
        plot(ax, [x(from) x(to)] + ox, [y(from) y(to)] + oy, '-', 'Color', color, 'LineWidth', 2.5);
        L = min(2.5, len/2); W = L/2;
        px = x(from) + 0.65*dx + ox; py = y(from) + 0.65*dy + oy;
        fill(ax, px + [L/2*ux, -L/2*ux - W*uy, -L/2*ux + W*uy], ...
                 py + [L/2*uy, -L/2*uy + W*ux, -L/2*uy - W*ux], color, 'EdgeColor', 'none');
    end

    %% ---------- 性能仿真 ----------
    function run_performance()
        counts = [10 20 30 40 80 160 300];
        set_status('正在运行性能仿真...', 'b');
        btn.perf.Enable = 'off';
        restore = onCleanup(@() enable_perf());
        drawnow;
        r = gpsr_performance(counts, efRange.Value, AREA, 20, 20);
        if ~isvalid(fig), return; end

        labels = string(counts);
        pos = 1:numel(counts);
        plot(axPerf(1), pos, r.reachableDelivery, 'g-o', pos, r.delivery, 'b-s', 'LineWidth', 2);
        legend(axPerf(1), {'仅可达节点对', '全部节点对'}, 'Location', 'southeast');
        ylim(axPerf(1), [0 1.05]);
        plot(axPerf(2), pos, r.hops, 'r-s', 'LineWidth', 2);
        bar(axPerf(3), pos, r.voidRate, 0.6, 'FaceColor', [0.8 0.2 0.2]);
        for k = 1:3
            title(axPerf(k), perfTitle{k});
            xlabel(axPerf(k), '节点数量');
            grid(axPerf(k), 'on');
            set(axPerf(k), 'XTick', pos, 'XTickLabel', labels, 'XLim', [0.5 numel(pos)+0.5]);
        end
        set_status(sprintf('性能仿真完成：通信半径 %g m，每组 20 个随机拓扑 × 20 对节点', ...
            efRange.Value), 'g');
    end

    function enable_perf()
        if isvalid(fig), btn.perf.Enable = 'on'; end
    end

    %% ---------- 其他 ----------
    function set_status(message, color)
        colors = struct('g', [0 0.5 0], 'r', [0.7 0 0], 'b', [0 0 0.7], 'k', [0.2 0.2 0.2]);
        lblStatus.Text = message;
        lblStatus.FontColor = colors.(color);
    end

    function s = get_state()
        s = struct('state', state, 'x', x, 'y', y, 'src', src, 'dst', dst, ...
            'path', path, 'hopMode', hopMode, 'status', lblStatus.Text);
    end
end
