function obj = flat_start(obj,mode)
    % flat_start - Initialize bus voltages in a common reference frame.
    %
    %   obj = obj.flat_start() sets all angles to zero and uses the
    %   midpoints of voltage and finite reactive generation limits.
    %   For an unbounded Q interval, keep the supplied QG in MVAr,
    %   clipping it to the finite limit if only one side is bounded.
    %
    %   obj = obj.flat_start('unit') sets V = 1 + j0 at every bus and
    %   keeps the input dispatch. The serial driver uses this form for
    %   start = 'flat'. Apply it before splitting the network so that
    %   each core voltage and all its copies start at the same value.
    %
    % See also MatPowerCasefile.assign_bus_area, splitMPC.split_mpc.

    [~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, VM, VA, ~, ~, VMAX, VMIN] = idx_bus;
    % Zero voltage angles give W = 0 at all buses, satisfying the
    % rectangular reference equation even before the first local solve.
    obj.bus(:,VA) = 0;
    if nargin > 1
        validatestring(mode, {'unit'});
        obj.bus(:,VM) = 1;
        return
    end
    % Historical examples start at the midpoint of each individual
    % interval. A fixed voltage or reactive output stays at that value.
    [~, ~, QG, QMAX, QMIN] = idx_gen;
    Vmax = obj.bus(:,VMAX);
    Vmin = obj.bus(:,VMIN);
    obj.bus(:,VM) = (Vmax+Vmin)/2;

    % In case1354pegase two machines have QMIN = -Inf and QMAX = Inf.
    % Their interval has no midpoint. Project the original dispatch
    % onto the interval first, then average only finite pairs. Leave
    % QMIN and QMAX intact for the OPF bounds.
    Qgmax = obj.gen(:,QMAX);
    Qgmin = obj.gen(:,QMIN);
    bounded = isfinite(Qgmin) & isfinite(Qgmax);
    Qg = min(max(obj.gen(:,QG), Qgmin), Qgmax);
    Qg(bounded) = (Qgmin(bounded) + Qgmax(bounded))/2;
    obj.gen(:,QG) = Qg;
end
