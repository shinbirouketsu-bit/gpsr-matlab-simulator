function net = gpsr_network(x, y, commRange)
%GPSR_NETWORK 由节点坐标和通信半径构建网络拓扑。
%   net.adj    单位圆盘图邻接矩阵（贪婪转发使用）
%   net.planar Gabriel 平面子图邻接矩阵（周界转发使用）
%   net.dist   节点间欧氏距离矩阵
%
%   假设：节点坐标互不相同，链路双向且通信半径一致。

    x = x(:);
    y = y(:);
    n = numel(x);
    dist = hypot(x - x', y - y');
    adj = dist <= commRange & ~eye(n);

    % Gabriel 图：以 uv 为直径的圆内（含圆周）没有其他节点 w，才保留边 uv。
    % 圆周上的点也算，否则正方形的两条对角线会同时保留并相交。
    % 圆内的 w 必定同时是 u、v 的邻居，所以每个节点只需要邻居位置信息。
    planar = adj;
    d2 = dist.^2;
    for u = 1:n
        nb = find(adj(u, :));
        blocked = d2(u, nb)' + d2(nb, nb) <= d2(u, nb) * (1 + 1e-12);
        blocked(1:numel(nb)+1:end) = false;      % w 不能是 v 自己
        planar(u, nb) = ~any(blocked, 1);
    end
    planar = planar & planar';

    net = struct('x', x, 'y', y, 'range', commRange, ...
        'dist', dist, 'adj', adj, 'planar', planar);
end
