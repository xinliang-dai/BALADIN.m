function obj = create_conn_info(obj,idx_conn)
    % create_conn_info - Record both endpoint regions of each tie line.
    %
    %   obj = obj.create_conn_info(idx_conn)
    %
    %   idx_conn lists tie-line rows of the parent branch matrix.
    %   obj.conn_info has one row per input row in the same order,
    %   with columns [from_region to_region from_bus to_bus].
    %   obj.global_info.id_conn keeps the corresponding branch rows.
    %   obj.Nconn counts circuits, including each parallel branch.
    %
    % See also splitMPC.split_mpc, splitMPC.find_branch, idx_brch, idx_bus.

    [~, ~, ~, ~, ~, ~, ~, ~, ~, ~, BUS_AREA] = idx_bus;
    [F_BUS, T_BUS] = idx_brch;

    % Keep the physical from and to ends. A reversed row would swap
    % which region owns each endpoint in the consensus equations.
    idx_conn = idx_conn(:);
    from_bus      = obj.branch(idx_conn,F_BUS);
    to_bus        = obj.branch(idx_conn,T_BUS);

    % Internal bus numbers index the parent bus matrix directly. Parallel
    % lines can give identical tuples here and still count as separate lines.
    from_region   = obj.bus(from_bus, BUS_AREA);
    to_region     = obj.bus(to_bus, BUS_AREA);
    obj.global_info.id_conn = idx_conn;
    obj.conn_info = [from_region, to_region, from_bus, to_bus];
    obj.Nconn = size(obj.conn_info,1);
end
