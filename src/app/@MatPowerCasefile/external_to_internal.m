function [i2e,map_or_case,obj] = external_to_internal(obj)
    % external_to_internal - Number buses consecutively in current row order.
    %
    %   [i2e, obj] = obj.external_to_internal()
    %   [i2e, e2i, obj] = obj.external_to_internal()
    %
    %   i2e(j) is the old bus number for new bus j. The returned object
    %   stores both directions, so obj.internal_to_external() can restore
    %   the old numbers. For a regional case these are the parent bus IDs.
    %   Repeating this call on a numbered region retains its original map.
    %
    % See also MatPowerCasefile.internal_to_external, ext2int, splitMPC.create_local_mpc.

    % The matrix form of ext2int updates BUS_I, GEN_BUS, F_BUS and T_BUS
    % together. It keeps all rows in place, preserving the order of core
    % and copy buses and the correspondence of generator and cost rows.
    [~,~,~,~,BUS_I] = idx_bus;
    nb = size(obj.bus,1);
    if numel(obj.i2e) == nb && isequal(obj.bus(:,BUS_I), (1:nb)')
        % Some older OPF builders number a case that split_mpc has
        % already numbered. An identity map would lose its parent IDs.
        i2e = obj.i2e;
    else
        [i2e, obj.bus, obj.gen, obj.branch] = ext2int(obj.bus,obj.gen,obj.branch);
        obj.i2e = i2e;
    end

    % A region may contain only a subset of the parent bus numbers. Size
    % the inverse map to the largest included number and leave gaps at
    % zero. For each included bus, e2i(i2e(j)) then equals j.
    e2i = zeros(max(i2e),1);
    e2i(i2e) = (1:nb)';
    % A split parent holds one inverse map per region. Do not overwrite
    % those cells with the single inverse map computed here.
    if ~iscell(obj.e2i)
        obj.e2i = e2i;
    end

    % The splitter takes the case as output two. A third output lets
    % callers inspect the inverse map before the renumbered case.
    if nargout == 3
        map_or_case = e2i;
    else
        map_or_case = obj;
    end
end
