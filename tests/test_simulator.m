function tests = test_simulator
%TEST_SIMULATOR 通过按钮回调和模拟点击检查界面流程
    tests = functiontests(localfunctions);
end

function setupOnce(t)
    t.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(fileparts(mfilename('fullpath')))));
end

function setup(t)
    t.TestData.app = gpsr_simulator;
    t.addTeardown(@() delete(t.TestData.app.fig));
end

function testPerimeterDemoAndDrag(t)
    app = t.TestData.app;
    push(app.btn.perimeter);
    app.press(40, 80); app.press(80, 80);
    s = app.get();
    verifyEqual(t, s.path([1 end]), [1 9]);
    verifyTrue(t, any(s.hopMode == 1));
    app.press(60, 40); app.drag(60, 0); app.release();      % 拖走节点 5 后网络断开
    s = app.get();
    verifyEmpty(t, s.path);
    verifyTrue(t, contains(s.status, '失败'));
    app.press(60, 0); app.drag(60, 40); app.release();
    verifyNotEmpty(t, app.get().path);
end

function testRangeChangeRecomputesRoute(t)
    app = t.TestData.app;
    push(app.btn.greedy);
    s = app.get();
    app.press(s.x(1), s.y(1)); app.press(s.x(10), s.y(10));
    verifyNotEmpty(t, app.get().path);
    app.range.Value = 5;
    app.range.ValueChangedFcn(app.range, []);
    verifyEmpty(t, app.get().path);
    push(app.btn.reselect);
    verifyEqual(t, app.get().state, 'select_src');
end

function testDrawing(t)
    app = t.TestData.app;
    push(app.btn.draw);
    push(app.btn.done);
    verifyEqual(t, app.get().state, 'drawing');
    app.press(10, 10); app.press(10, 10); app.press(30, 10); app.press(-5, 10);
    verifyEqual(t, numel(app.get().x), 2);
    push(app.btn.done);
    app.press(10, 10); app.press(30, 10);
    verifyEqual(t, app.get().path, [1 2]);
end

function testPerformanceAndClear(t)
    app = t.TestData.app;
    push(app.btn.random);
    push(app.btn.perf);
    line = findobj(app.axPerf(1), 'Type', 'line', 'Marker', 'o');
    verifyEqual(t, line.YData, ones(1, 7));
    verifyEqual(t, char(app.btn.perf.Enable), 'on');
    push(app.btn.clear);
    for k = 1:3, verifyEmpty(t, app.axPerf(k).Children); end
    verifyEmpty(t, app.get().x);
end

function push(b)
    b.ButtonPushedFcn(b, []);
end
