function mpc = create_local_mpc(obj,id_core_bus,id_copy_bus,...
        id_branch,id_conn,id_gen)
    % create_local_mpc - Extract one regional network from the parent case.
    %
    %   mpc = obj.create_local_mpc(id_core_bus, id_copy_bus, ...
    %       id_branch, id_conn, id_gen)
    %
    %   Inputs (column vectors in parent case numbering)
    %     id_core_bus  Bus numbers owned by this region.
    %     id_copy_bus  Neighboring bus numbers at the far ends of tie lines.
    %     id_branch    Branch rows with both ends in this region.
    %     id_conn      Tie-line rows with one end in this region.
    %     id_gen       Generator rows at core buses.
    %
    %   The returned MatPowerCasefile uses consecutive local bus numbers.
    %   For any bus k included here, mpc.e2i(k) gives its local number.
    %   Conversely, mpc.i2e(j) is the parent bus for local row j.
    %   The local case includes copies for evaluating boundary currents.
    %   Only the core rows have independent power balance equations.
    %
    % See also splitMPC.split_mpc, MatPowerCasefile.external_to_internal.

    mpc           = MatPowerCasefile;
    mpc.baseMVA   = obj.baseMVA;
    mpc.version   = obj.version;
    mpc.type      = obj.type;

    % Parent bus numbers equal row indices. Put core buses first so the
    % first numel(id_core_bus) rows identify the power balance equations.
    % The remaining rows supply voltages for the other ends of tie lines.
    id_core_copy  = vertcat(id_core_bus,id_copy_bus);
    mpc.bus       = obj.bus(id_core_copy,:);
    mpc.gen       = obj.gen(id_gen,:);
    % Use the same permutation for the optional MATPOWER bus labels.
    % A copy retains its parent's name and BUS_AREA so its owner is clear.
    if ~isempty(obj.bus_name)
        names = obj.bus_name;
        if iscell(names) || isstring(names)
            names = names(:);
        end
        mpc.bus_name = names(id_core_copy,:);
    end

    % Append tie lines after internal branches. Preserve each branch's
    % orientation, since its tap and phase shift refer to the from end.
    id_all_branch = vertcat(id_branch,id_conn);
    mpc.branch    = obj.branch(id_all_branch,:);

    % Power-flow data may have no costs. When present, MATPOWER orders
    % active costs by generator, then optional reactive costs in the same
    % order. Keep both blocks aligned on export. The serial OPF driver
    % accepts active costs only and checks that restriction before splitting.
    if ~isempty(obj.gencost)
        ng = size(obj.gen,1);
        if size(obj.gencost,1) == ng
            id_cost = id_gen;
        elseif size(obj.gencost,1) == 2*ng
            id_cost = [id_gen; ng+id_gen];
        else
            error('baladin:cost','Expected one or two cost rows per generator.');
        end
        mpc.gencost = obj.gencost(id_cost,:);
    end

    % Update bus references only after collecting both ends of every
    % line. With Vlocal = Vparent(mpc.i2e), the first numel(id_core_bus)
    % entries of Ylocal*Vlocal equal the corresponding parent currents.
    % The copy rows lack the rest of their owner's incident branches.
    [~,mpc]       = mpc.external_to_internal;
end
