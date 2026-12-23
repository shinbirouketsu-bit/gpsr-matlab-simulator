function [path, hopMode, info] = gpsr_route(net, src, dst)
%GPSR_ROUTE 用 GPSR（贪婪 + 周界转发）计算 src 到 dst 的路径。
%   path    节点序列；无法送达时为空
%   hopMode 每一跳的模式：0 = 贪婪，1 = 周界
%   info    delivered / usedPerimeter / faceChanges / visited（含失败时走过的节点）
%
%   参考：B. Karp, H. T. Kung, "GPSR: Greedy Perimeter Stateless Routing
%   for Wireless Networks", MobiCom 2000.
%
%   周界模式下数据包携带的字段（与论文对应）：
%     Lp  进入周界模式的位置
%     Lf  进入当前面的位置，这里用它在线段 Lp-D 上的比例 lf（0~1）表示
%     e0  当前面上走过的第一条有向边

    path = [];
    hopMode = [];
    info = struct('delivered', false, 'usedPerimeter', false, ...
        'faceChanges', 0, 'visited', src);

    cur = src;
    prev = 0;
    perimeter = false;
    lp = 0;
    lf = 0;
    e0 = [0 0];
    visited = src;
    modes = [];

    % 算法本身保证终止，这个上限只是防止浮点误差造成死循环。
    maxHops = 10 * numel(net.x)^2 + 100;

    while cur ~= dst && numel(modes) < maxHops
        % 比进入周界的位置更接近目的节点：恢复贪婪模式
        if perimeter && net.dist(cur, dst) < net.dist(lp, dst)
            perimeter = false;
        end

        if ~perimeter
            next = greedy_next(net, cur, dst);
            if next == 0                          % 遇到路由空洞，进入周界模式
                perimeter = true;
                info.usedPerimeter = true;
                lp = cur;
                lf = 0;
                next = next_ccw(net, cur, dst);   % 从 cur->D 方向逆时针第一条边
                if next == 0, break; end          % 没有任何邻居
                e0 = [cur next];
            end
        else
            next = next_ccw(net, cur, prev);      % 右手规则
            changed = false;
            % 下一条边若在更靠近 D 处穿过 Lp-D，就不走它，换到相邻的面
            t = crossing(net, lp, dst, cur, next);
            while t > lf
                lf = t;
                changed = true;
                info.faceChanges = info.faceChanges + 1;
                next = next_ccw(net, cur, next);
                t = crossing(net, lp, dst, cur, next);
            end
            if changed
                e0 = [cur next];
            elseif isequal([cur next], e0)
                break;                            % 绕当前面一整圈仍无进展：不可达
            end
        end

        modes(end+1) = double(perimeter); %#ok<AGROW>
        visited(end+1) = next;            %#ok<AGROW>
        prev = cur;
        cur = next;
    end

    info.visited = visited;
    info.delivered = cur == dst;
    if info.delivered
        path = visited;
        hopMode = modes;
    end
end

function next = greedy_next(net, cur, dst)
% 选择离目的节点最近、且比当前节点更近的邻居；没有则返回 0。
    nb = find(net.adj(cur, :));
    [d, k] = min(net.dist(nb, dst));
    if ~isempty(nb) && d < net.dist(cur, dst)
        next = nb(k);
    else
        next = 0;
    end
end

function next = next_ccw(net, cur, ref)
% 在平面图上，从 cur->ref 方向开始逆时针旋转遇到的第一条边。
% ref 自己排在最后，只有走进死胡同时才原路返回。
    nb = find(net.planar(cur, :));
    if isempty(nb)
        next = 0;
        return;
    end
    a0 = atan2(net.y(ref) - net.y(cur), net.x(ref) - net.x(cur));
    ang = mod(atan2(net.y(nb) - net.y(cur), net.x(nb) - net.x(cur)) - a0, 2*pi);
    ang(nb == ref) = 2*pi;
    [~, k] = min(ang);
    next = nb(k);
end

function t = crossing(net, lp, dst, a, b)
% 边 ab 与线段 Lp-D 的交点在 Lp-D 上的比例（0 = Lp，1 = D）；不相交返回 -1。
    t = -1;
    dx = net.x(dst) - net.x(lp);
    dy = net.y(dst) - net.y(lp);
    ax = net.x(a) - net.x(lp);  ay = net.y(a) - net.y(lp);
    bx = net.x(b) - net.x(lp);  by = net.y(b) - net.y(lp);
    sa = dx*ay - dy*ax;
    sb = dx*by - dy*bx;
    if sa * sb >= 0, return; end                  % 两端在同侧或端点在线上
    s = sa / (sa - sb);
    u = ((ax + s*(bx-ax))*dx + (ay + s*(by-ay))*dy) / (dx^2 + dy^2);
    if u >= 0 && u <= 1, t = u; end
end
