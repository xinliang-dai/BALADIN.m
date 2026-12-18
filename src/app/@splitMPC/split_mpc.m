function obj = split_mpc(obj)
    % split_mpc - Build one local case per region and record the tie lines.
    %
    %   net = net.split_mpc()
    %
    %   Input
    %     net  splitMPC object with regions numbered 1 through Nregion.
    %          Parent bus numbers must equal their row indices in net.bus.
    %          This method partitions every supplied row. Use ext2int
    %          on a full MATPOWER case to filter offline equipment first.
    %
    %   Output
    %     net  Updated object with the following data for region i
    %
    %       mpc_local(i)                 Local case with core buses first,
    %                                    then copies of neighboring buses.
    %       global_info.id_core_bus{i}   Parent numbers of the core buses.
    %       global_info.id_copy_bus{i}   Parent numbers of the copy buses.
    %       global_info.id_gen{i}        Parent generator rows at core buses.
    %       global_info.id_branch{i}     Parent rows of local branches,
    %                                    internal lines followed by ties.
    %       global_info.id_conn          Parent branch row per conn_info row.
    %       mpc_local(i).i2e(j)          Parent number of local bus j.
    %       e2i{i}(k)                    Local number of parent bus k when
    %                                    it belongs to this local case.
    %
    %   net.conn_info has Nconn rows and four columns in the order
    %   [from_region to_region from_bus to_bus]. Rows follow the parent
    %   branch order and retain its orientation and bus numbering.
    %
    %   Example
    %     define_constants;
    %     mpc = ext2int(loadcase('case9'));
    %     mpc.bus([2 7 8 9], BUS_AREA) = 2;
    %     net = splitMPC(mpc);
    %     net = net.split_mpc();
    %     net.global_info.id_copy_bus{1}    % [7; 9]
    %     net.e2i{1}(9)                    % Local bus 7 in region 1
    %     net.global_info.id_conn          % Parent branch rows [5; 9]
    %
    % See also splitMPC, splitMPC.find_branch, splitMPC.create_local_mpc.

    % Local extraction uses BUS_I directly as a parent row index. Even a
    % permutation of 1:nb would silently associate the wrong bus data
    % with a generator, tap or shunt. Keep external IDs in MATPOWER's
    % order.bus.i2e until the complete solution has been assembled.
    [~,~,~,~,BUS_I,~,~,~,~,~,BUS_AREA] = idx_bus;
    nb = size(obj.bus,1);
    if nb == 0 || ~isequal(obj.bus(:,BUS_I),(1:nb)')
        error('baladin:numbering', ...
            'Expected BUS_I to match parent rows 1:nb. Use ext2int before splitting.');
    end
    % A generator at a missing bus or a line with both ends missing
    % would evade every regional membership test. Check the references
    % once here, before separating the parent into smaller cases.
    GEN_BUS = idx_gen;
    [F_BUS,T_BUS] = idx_brch;
    refs = [obj.gen(:,GEN_BUS); obj.branch(:,F_BUS); obj.branch(:,T_BUS)];
    if ~isreal(refs) || any(refs < 1 | refs > nb | refs ~= fix(refs))
        error('baladin:busIDs','Generator and branch buses must index the parent bus table.');
    end

    % assign_bus_area can be called after construction or between splits.
    % Read the current labels before allocating any regional tables.
    % Requiring every index from 1 to N avoids empty regions and also
    % prevents a large external area ID from determining the array size.
    labels = unique(obj.bus(:,BUS_AREA));
    if ~isequal(labels,(1:numel(labels))')
        error('baladin:region','Use consecutive BUS_AREA labels starting at 1.');
    end
    obj.Nregion = numel(labels);
    mpc(1,obj.Nregion) = MatPowerCasefile;
    [obj.global_info.id_core_bus, obj.global_info.id_copy_bus, ...
        obj.global_info.id_gen, obj.global_info.id_branch, obj.e2i, ...
        idx_conn_global] = deal(cell(obj.Nregion,1));

    for i = 1:obj.Nregion
        % These indices all refer to the parent. The same generator
        % cannot occur in two regions, even if its bus has several copies.
        id_core_bus = obj.find_core_bus(i);
        [id_branch, id_conn, id_copy_bus] = obj.find_branch(id_core_bus);
        id_gen = obj.find_gen(id_core_bus);
        mpc(i) = obj.create_local_mpc(id_core_bus, id_copy_bus, ...
            id_branch, id_conn, id_gen);

        % Keep the parent indices so consensus constraints can match each
        % copy to its core bus after the local cases have been renumbered.
        obj.e2i{i} = mpc(i).e2i;
        obj.global_info.id_core_bus{i} = id_core_bus;
        obj.global_info.id_copy_bus{i} = id_copy_bus;
        obj.global_info.id_gen{i} = id_gen;
        obj.global_info.id_branch{i} = [id_branch; id_conn];
        idx_conn_global{i} = id_conn;
    end

    % Each endpoint region needs the physical tie in its own Ybus.
    % Count it once in the parent by branch row. unique also restores
    % parent order and keeps parallel circuits with identical endpoints.
    idx_conn_global = unique(vertcat(idx_conn_global{:}));
    obj = obj.create_conn_info(idx_conn_global);
    obj.mpc_local = mpc;
end
