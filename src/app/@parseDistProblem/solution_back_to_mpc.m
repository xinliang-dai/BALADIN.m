function [bus, gen, branch] = solution_back_to_mpc(obj, xopt, entries, type)
    % solution_back_to_mpc - Map regional states back to the parent network.
    %
    %   [bus, gen, branch] = obj.solution_back_to_mpc(xopt, entries, type)
    %   mpc = obj.solution_back_to_mpc(xopt, entries, type)
    %
    %   xopt contains one state vector per region, either in a cell array
    %   or stacked by region. entries{i} indexes the four blocks of state i.
    %   The four blocks are [U; W; Pg; Qg] in per unit. Omitting type
    %   selects the same rectangular coordinates as create_distributed_opf.
    %
    %   The three matrices use the parent case's internal numbering.
    %   The single-output form returns a MATPOWER case struct. It undoes
    %   any saved area sort, then applies MATPOWER internal numbering.
    %
    % See also parseDistProblem.create_distributed_opf, parseDistProblem.calc_branch_flow.

    % Named MATPOWER columns distinguish bus numbers from generator rows.
    [~, ~, ~, ~, BUS_I, ~, ~, ~, ~, ~, ~, VM, VA] = idx_bus;
    [GEN_BUS, PG, QG, ~, ~, VG] = idx_gen;
    if nargin > 3 && ~strcmp(type,'rectangular')
        error('baladin:coordinates','Expected ''rectangular''.');
    end
    % Keep region boundaries intact. A bad cell length must not shift
    % another region's voltages or generator dispatch into the wrong rows.
    xopt = regional_states(xopt,entries,obj.Nregion);
    [ang, mag] = deal(zeros(size(obj.bus,1),1));
    [p, q] = deal(zeros(size(obj.gen,1),1));

    for i = 1:obj.Nregion
        entry_i = entries{i};
        xi = full(xopt{i}(:));
        % split_mpc puts core buses before copies. Restore only the owner's
        % voltage. Averaging copies here would mask consensus errors.
        if iscell(obj.global_info)
            % Older saved partitions store one structure per region.
            core = obj.global_info{i}.id_core_bus;
            generators = obj.global_info{i}.id_gen;
        else
            core = obj.global_info.id_core_bus{i};
            generators = obj.global_info.id_gen{i};
        end
        Ncore = numel(core);
        idx_ang = entry_i{1}(1:Ncore);
        idx_mag = entry_i{2}(1:Ncore);
        idx_pg = entry_i{3};
        idx_qg = entry_i{4};
        % The first two blocks contain real and imaginary voltage.
        V = complex(xi(idx_ang), xi(idx_mag));
        ang(core) = angle(V);
        mag(core) = abs(V);

        % Regions can interleave in the parent case. Scatter by the stored
        % row indices, including distinct generators sharing a single bus.
        if ~isempty(generators)
            p(generators) = xi(idx_pg);
            q(generators) = xi(idx_qg);
        end
    end
    obj.bus(:,VA) = ang*180/pi;
    obj.bus(:,VM) = mag;
    % Recompute every physical line once, even if both adjacent regions
    % included that tie line in their local models.
    obj = obj.calc_branch_flow;
    % Regional states use the case base. MATPOWER reports MW and MVAr.
    obj.gen(:,PG) = p*obj.baseMVA;
    obj.gen(:,QG) = q*obj.baseMVA;
    obj.gen(:,VG) = obj.bus(obj.gen(:,GEN_BUS), VM);
    if nargout<2
        % A parent built directly from an internal MATPOWER struct has no
        % legacy i2e map. Only undo bus sorting if that map was recorded.
        if ~isempty(obj.i2e)
            obj = obj.internal_to_external;
        end
        mpc = copy_object(obj);
        if isfield(mpc, 'i2e')
            mpc = rmfield(mpc,'i2e');
        end
        [mpc.bus,order] = sortrows(mpc.bus,BUS_I);
        if isfield(mpc,'bus_name')
            % A caller may supply a row vector of labels. Keep one
            % label per bus row when undoing the area permutation.
            if iscell(mpc.bus_name) || isstring(mpc.bus_name)
                mpc.bus_name = mpc.bus_name(:);
            end
            mpc.bus_name = mpc.bus_name(order,:);
        end
        mpc = ext2int(mpc);
        bus = mpc;
    else
        [bus, gen, branch] = deal(obj.bus, obj.gen, obj.branch);
    end
end

function states = regional_states(x,entries,n)
    % A stacked solution includes both the core and copy voltages.
    % Count all four blocks, even when Pg and Qg are empty.
    if numel(entries) ~= n
        error('baladin:stateSize','Expected one index map per region.');
    end
    sizes = cellfun(@(e) sum(cellfun(@numel,e(1:4))),entries(:));
    if iscell(x)
        if numel(x) ~= n || ~all(cellfun(@isvector,x(:))) || ...
                ~isequal(cellfun(@numel,x(:)),sizes)
            error('baladin:stateSize','Each regional state must match its index map.');
        end
        states = x;
    else
        if ~isvector(x) || numel(x) ~= sum(sizes)
            error('baladin:stateSize','Expected a stacked vector of %d states.',sum(sizes));
        end
        states = mat2cell(x(:),sizes,1);
    end
end
