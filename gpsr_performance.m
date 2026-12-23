function r = gpsr_performance(counts, commRange, area, numTopologies, pairsPerTopology)
%GPSR_PERFORMANCE 不同节点数下的 GPSR 性能统计（随机均匀分布拓扑）。
%   r.delivery          全部节点对的投递率（网络本身不连通也算失败）
%   r.reachableDelivery 只统计连通节点对的投递率（衡量路由算法本身）
%   r.hops              送达分组的平均跳数
%   r.voidRate          遇到路由空洞（进入周界模式）的分组比例

    m = numel(counts);
    r = struct('counts', counts, 'delivery', nan(1, m), ...
        'reachableDelivery', nan(1, m), 'hops', nan(1, m), 'voidRate', nan(1, m));
    total = numTopologies * pairsPerTopology;

    for i = 1:m
        n = counts(i);
        delivered = 0; reachable = 0; hops = 0; voids = 0;
        for k = 1:numTopologies
            net = gpsr_network(area*rand(n, 1), area*rand(n, 1), commRange);
            comp = conncomp(graph(net.adj));
            for j = 1:pairsPerTopology
                pair = randperm(n, 2);
                [~, hopMode, info] = gpsr_route(net, pair(1), pair(2));
                reachable = reachable + (comp(pair(1)) == comp(pair(2)));
                delivered = delivered + info.delivered;
                hops = hops + numel(hopMode);
                voids = voids + info.usedPerimeter;
            end
        end
        r.delivery(i) = delivered / total;
        r.voidRate(i) = voids / total;
        if reachable > 0, r.reachableDelivery(i) = delivered / reachable; end
        if delivered > 0, r.hops(i) = hops / delivered; end
    end
end
