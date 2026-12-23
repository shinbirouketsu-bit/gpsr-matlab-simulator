function tests = test_gpsr
%TEST_GPSR 运行方式：results = runtests('tests')
    tests = functiontests(localfunctions);
end

function setupOnce(t)
    t.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(fileparts(mfilename('fullpath')))));
end

function testGreedyLine(t)
    [p, m, info] = gpsr_route(gpsr_network(0:20:100, zeros(1,6), 25), 1, 6);
    verifyEqual(t, p, 1:6);
    verifyEqual(t, m, zeros(1,5));
    verifyFalse(t, info.usedPerimeter);
end

function testPerimeterDemoBothDirections(t)
    x = [40 40 40 40 60 80 60 80 80];
    y = [80 70 60 50 40 50 20 70 80];
    net = gpsr_network(x, y, 25);
    for pair = [1 9; 9 1]'
        [p, m, info] = gpsr_route(net, pair(1), pair(2));
        verifyTrue(t, info.delivered && info.usedPerimeter);
        verifyTrue(t, any(m == 1) && any(m == 0));
        checkPath(t, net, p, m);
    end
end

function testIsolatedAndPartitioned(t)
    net = gpsr_network([0 10 80 90], [0 0 0 0], 15);
    [p, ~, info] = gpsr_route(net, 1, 4);
    verifyEmpty(t, p);
    verifyFalse(t, info.delivered);
    [p, ~, info] = gpsr_route(gpsr_network([0 50], [0 0], 10), 1, 2);
    verifyEmpty(t, p);
    verifyFalse(t, info.delivered);
end

function testGabrielIsPlanarAndKeepsConnectivity(t)
    rng(1);
    for k = 1:60
        if k <= 5
            [gx, gy] = meshgrid(0:10:50);          % 规则网格：四点共圆
            x = gx(:); y = gy(:); r = 10 + 5*k;
        else
            x = 100*rand(40,1); y = 100*rand(40,1); r = 15 + 30*rand;
        end
        net = gpsr_network(x, y, r);
        verifyEqual(t, conncomp(graph(net.planar)), conncomp(graph(net.adj)));
        [a, b] = find(triu(net.planar));
        for i = 1:numel(a)
            j = i+1:numel(a);
            j = j(a(j) ~= a(i) & a(j) ~= b(i) & b(j) ~= a(i) & b(j) ~= b(i));
            c = side(x,y,a(i),b(i),a(j)) .* side(x,y,a(i),b(i),b(j)) < 0 & ...
                side(x,y,a(j),b(j),a(i)) .* side(x,y,a(j),b(j),b(i)) < 0;
            verifyFalse(t, any(c));
        end
    end
end

function testDeliveryMatchesConnectivity(t)
% 核心性质：连通则必达，不连通则必然判定失败。
    for seed = 1:400
        rng(seed);
        n = randi([5 80]);
        net = gpsr_network(100*rand(n,1), 100*rand(n,1), 12 + 20*rand);
        comp = conncomp(graph(net.adj));
        for k = 1:25
            pair = randperm(n, 2);
            [p, m, info] = gpsr_route(net, pair(1), pair(2));
            verifyEqual(t, info.delivered, comp(pair(1)) == comp(pair(2)), ...
                sprintf('seed=%d src=%d dst=%d', seed, pair));
            if info.delivered, checkPath(t, net, p, m); end
        end
    end
end

function testDeliveryOnGrids(t)
% 带空洞的规则网格：大量共线、共圆的退化情况。
    for seed = 1:100
        rng(seed);
        [gx, gy] = meshgrid(0:10:90);
        keep = rand(100,1) > 0.35;
        net = gpsr_network(gx(keep), gy(keep), 10 + 5*randi([0 2]));
        comp = conncomp(graph(net.adj));
        for k = 1:25
            pair = randperm(nnz(keep), 2);
            [~, ~, info] = gpsr_route(net, pair(1), pair(2));
            verifyEqual(t, info.delivered, comp(pair(1)) == comp(pair(2)), ...
                sprintf('seed=%d src=%d dst=%d', seed, pair));
        end
    end
end

function testFaceChange(t)
% Gabriel 图上的随机测试没有触发过换面，这里换成任意平面图来覆盖这段逻辑。
    changed = 0;
    for seed = 1:60
        rng(seed);
        net = gpsr_network(100*rand(20,1), 100*rand(20,1), 35);
        net.planar = random_planar(net);
        comp = conncomp(graph(net.planar));
        for s = 1:20
            for d = setdiff(find(comp == comp(s)), s)
                [p, m, info] = gpsr_route(net, s, d);
                if info.faceChanges > 0
                    changed = changed + 1;
                    verifyTrue(t, info.delivered);
                    if info.delivered, checkPath(t, net, p, m); end
                end
            end
        end
    end
    verifyGreaterThan(t, changed, 0);
end

function P = random_planar(net)
% 按随机顺序加入不与已有边相交的边
    [a, b] = find(triu(net.adj));
    order = randperm(numel(a));
    P = false(size(net.adj));
    ea = zeros(0,1); eb = zeros(0,1);
    for i = order
        u = a(i); v = b(i);
        k = ea ~= u & ea ~= v & eb ~= u & eb ~= v;
        p = ea(k); q = eb(k);
        hit = side(net.x,net.y,u,v,p) .* side(net.x,net.y,u,v,q) < 0 & ...
              side(net.x,net.y,p,q,u) .* side(net.x,net.y,p,q,v) < 0;
        if any(hit), continue; end
        P(u,v) = true; P(v,u) = true;
        ea(end+1,1) = u; eb(end+1,1) = v; %#ok<AGROW>
    end
end

function checkPath(t, net, p, m)
    idx = sub2ind(size(net.adj), p(1:end-1), p(2:end));
    verifyTrue(t, all(net.adj(idx)));
    verifyTrue(t, all(net.planar(idx(m == 1))));
    verifyEqual(t, numel(m), numel(p) - 1);
end

function s = side(x, y, a, b, c)
    s = (x(b)-x(a)).*(y(c)-y(a)) - (y(b)-y(a)).*(x(c)-x(a));
end
