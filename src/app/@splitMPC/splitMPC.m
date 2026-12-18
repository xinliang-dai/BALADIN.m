classdef splitMPC < MatPowerCasefile
    % splitMPC - Partition a MATPOWER case into regional networks.
    %
    %   net = splitMPC(mpc)
    %   net = net.split_mpc()
    %
    %   Each region owns the buses assigned to it by BUS_AREA (core buses).
    %   A region needs one voltage copy for each distinct neighboring bus
    %   at the far end of a tie line. Even if several lines reach that
    %   bus, one copy supplies the voltage for all their flow equations.
    %   In rectangular coordinates consensus sets U_copy = U_owner and
    %   W_copy = W_owner, where V = U + 1j*W. Only the owner enforces
    %   nodal power balance and carries the generators at the bus.
    %
    %   Input
    %     mpc  MATPOWER case struct, MatPowerCasefile object or case name.
    %          For a name the constructor calls ext2int. Supply a struct
    %          or object in internal order to keep its current rows.
    %
    %   Use consecutive BUS_AREA labels starting at 1. This is a value
    %   class. Keep the returned object and repeat split_mpc after any
    %   change to the parent tables or partition.
    %
    %   Three numbering systems can coexist. MATPOWER's order.bus.i2e
    %   maps full-network rows to original case IDs. Within each region,
    %   mpc_local(i).i2e(j) maps local row j to a full-network row k.
    %   The inverse lookup e2i{i}(k) returns j for a bus in that region.
    %
    %   Example
    %     net = splitMPC('case9');
    %     net = net.assign_bus_area([1 2 1 1 1 1 2 2 2]);
    %     net = net.split_mpc();
    %     net.conn_info    % [1 2 6 7; 2 1 9 4]
    %     net.e2i{1}(9)    % Parent bus 9 is local bus 7 in region 1
    %
    % See also splitMPC.split_mpc, splitMPC.find_branch, ext2int, idx_bus.

    properties
        Nregion      % Region count, refreshed from BUS_AREA at each split.
        Nconn        % Number of tie lines, counting each branch row once.
        mpc_local    % Array of MatPowerCasefile objects indexed by region.
        global_info  % Parent bus, generator and branch rows for local tables.
        conn_info    % Tie lines as [from_region to_region from_bus to_bus].
        fref         % Optional reference cost, unused during partitioning.
    end

    methods
        function obj = splitMPC(mpc)
            % splitMPC - Read regional assignments from a MATPOWER case.
            %   net = splitMPC(mpc) initializes Nregion from BUS_AREA.
            %   Case names trigger internal numbering via ext2int. For a
            %   struct or object, supply bus numbers equal to bus row indices.
            %
            % See also splitMPC.split_mpc, ext2int.

            [~, ~, ~, ~, ~, ~, ~, ~, ~, ~, BUS_AREA] = idx_bus;
            obj  = obj@MatPowerCasefile(mpc);
            if ~isempty(obj.bus)
                obj.Nregion = max(obj.bus(:,BUS_AREA));
            end
        end

        % Export a local MATPOWER case.
        save_local_mpc(obj,fname,region)

        % Partition the parent and assemble local tables and maps.
        obj = split_mpc(obj)
        obj = create_conn_info(obj,idx_conn)
        mpc = create_local_mpc(obj,id_core_bus,id_copy_bus,id_branch,id_conn,id_gen)

        % Select parent rows for one region.
        id_core_bus = find_core_bus(obj,i)
        [id_branch,id_conn,id_copy_bus] = find_branch(obj,id_bus)
        id_gen = find_gen(obj,id_bus)
    end
end
