function [id_branch,id_conn,id_copy_bus] = find_branch(obj,id_bus)
    % find_branch - Find internal branches, tie lines and copy buses.
    %
    %   [id_branch, id_conn, id_copy_bus] = obj.find_branch(id_bus)
    %
    %   Input
    %     id_bus       Vector of core bus numbers in the parent case.
    %
    %   Outputs (column vectors)
    %     id_branch    Rows of obj.branch with both ends in the region.
    %     id_conn      Rows of obj.branch with exactly one end in the region.
    %     id_copy_bus  Sorted, unique bus numbers at the outside ends of
    %                  the tie lines, in the parent case's numbering.
    %
    %   The method checks all supplied branches, including offline rows.
    %   Branch indices preserve the parent orientation and row order.
    %   A remote bus shared by several ties appears once in id_copy_bus.
    %
    %   Example
    %     net = splitMPC(loadcase('case9'));
    %     [inside, ties, copies] = net.find_branch([1 3 4 5 6]);
    %     % inside = [1; 2; 3; 4], ties = [5; 9], copies = [7; 9]
    %
    % See also splitMPC.find_core_bus, splitMPC.split_mpc, idx_brch.

    [F_BUS, T_BUS] = idx_brch;

    % For a branch f -> t, the two membership flags have four cases.
    % Both true means internal. Both false means the line is outside.
    % Exactly one true means a tie, in either physical orientation.
    idx_from_region   = ismember(obj.branch(:,F_BUS),id_bus);
    idx_to_region     = ismember(obj.branch(:,T_BUS),id_bus);
    id_branch         = find(idx_from_region & idx_to_region);
    id_conn           = find(xor(idx_from_region,idx_to_region));

    % Copy f for an incoming line and t for an outgoing line. Applying
    % unique to bus numbers keeps one voltage pair per neighboring bus.
    % We keep every line row above because each adds its own admittance.
    idx_copy_bus_from = ~idx_from_region &  idx_to_region;
    idx_copy_bus_to   =  idx_from_region & ~idx_to_region;
    id_copy_bus       = unique(vertcat(obj.branch(idx_copy_bus_from,F_BUS),...
          obj.branch(idx_copy_bus_to,T_BUS)));
end
