function AA = create_local_consensus_matrix(obj, type, j)
    % create_local_consensus_matrix - Match each copy to its core voltage.
    %
    %   AA = obj.create_local_consensus_matrix('OPF')
    %   Aj = obj.create_local_consensus_matrix('OPF', j)
    %
    %   The first call returns one sparse matrix per region, with local
    %   columns ordered as in create_local_opf_rec. The second returns
    %   just the block for region j. The shared constraint is
    %
    %       AA{1}*x{1} + ... + AA{Nregion}*x{Nregion} = 0.
    %
    %   Each row has a +1 at the core bus and a -1 at its copy. For
    %   rectangular voltages, ang_* and mag_* index the first (U) and
    %   second (W) voltage blocks, respectively.
    %
    %   If region s copies bus k from region r, the two rows enforce
    %     U_r(k) - U_s(k) = 0    and    W_r(k) - W_s(k) = 0.
    %   The local column numbers generally differ between r and s.
    %   Each distinct (s,k) contributes exactly two rows, even if the
    %   regions share several lines incident on k. Thus AA{i} has
    %   2*sum(cellfun(@numel,obj.global_info.id_copy_bus)) rows.
    %
    % See also splitMPC.split_mpc, parseDistProblem.create_distributed_opf.

    % split_mpc stores one inverse numbering map per region.
    if nargin > 1, validatestring(type,{'OPF'}); end
    e2i = obj.e2i;

    % Each tie line involves two buses and two voltage components. Four
    % rows per line is an upper bound because copies can be shared.
    Nlam = 4*obj.Nconn;
    AA   = cell(obj.Nregion,1);

    [Ngen, Ncore, Nbus, Nx] = deal(zeros(obj.Nregion,1));
    for i = 1:obj.Nregion
        % Current partitions store one cell per region in each field.
        % Early saved cases store one structure per region instead.
        if iscell(obj.global_info)
            Ncore(i) = numel(obj.global_info{i}.id_core_bus);
            Nbus(i)  = Ncore(i) + numel(obj.global_info{i}.id_copy_bus);
            Ngen(i) = numel(obj.global_info{i}.id_gen);
        else
            Ncore(i) = numel(obj.global_info.id_core_bus{i});
            Nbus(i)  = Ncore(i) + numel(obj.global_info.id_copy_bus{i});
            Ngen(i) = numel(obj.global_info.id_gen{i});
        end
        % Pg and Qg each contribute one column per owned generator.
        % Neither block enters the voltage consensus equations.
        Nx(i) = Nbus(i)*2 + Ngen(i)*2;
        AA{i} = sparse(Nlam,Nx(i));
    end
    % Preserve the multiplier order used by the solver. Before removing
    % duplicates the four groups correspond to U_from, W_from, U_to,
    % W_to. In each group row i corresponds to conn_info(i,:).
    % A repeated copy leaves both of its entries empty in every block.
    Nrepeat = false(Nlam,1);
    for i = 1:obj.Nconn
        from_region  = obj.conn_info(i,1);
        to_region    = obj.conn_info(i,2);
        from_bus_ext = obj.conn_info(i,3);
        to_bus_ext   = obj.conn_info(i,4);
        % Match the from bus in the first two row groups. conn_info
        % uses parent bus IDs, so obtain each region's own column index.
        % core bus in from_region
        ang_core_idx  = e2i{from_region}(from_bus_ext);
        mag_core_idx  = ang_core_idx+Nbus(from_region);
        % copy bus in to_region
        ang_copy_idx  = e2i{to_region}(from_bus_ext);
        mag_copy_idx  = ang_copy_idx+Nbus(to_region);
        % A repeated copy in the same region already has both rows.
        % A core bus can also have copies in other regions, each of
        % which must retain its own pair of equations.
        if any(AA{to_region}(:,ang_copy_idx))
            Nrepeat([i, obj.Nconn+i]) = true;
        else
            AA{from_region}(i,ang_core_idx) = 1;
            AA{from_region}(obj.Nconn+i,mag_core_idx) = 1;
            AA{to_region}(i,ang_copy_idx) = -1;
            AA{to_region}(obj.Nconn+i,mag_copy_idx) = -1;
        end

        % The to bus reverses the owner and copy roles. Use the last
        % two row groups, keeping the positive sign on the owner.
        % core bus in to_region
        ang_core_idx  = e2i{to_region}(to_bus_ext);
        mag_core_idx  = ang_core_idx+Nbus(to_region);
        % copy bus in from_region
        ang_copy_idx  = e2i{from_region}(to_bus_ext);
        mag_copy_idx  = ang_copy_idx+Nbus(from_region);
        if any(AA{from_region}(:,ang_copy_idx))
            Nrepeat([obj.Nconn*2+i, obj.Nconn*3+i]) = true;
        else
            AA{to_region}(obj.Nconn*2+i,ang_core_idx) = 1;
            AA{to_region}(obj.Nconn*3+i,mag_core_idx) = 1;
            AA{from_region}(obj.Nconn*2+i,ang_copy_idx) = -1;
            AA{from_region}(obj.Nconn*3+i,mag_copy_idx) = -1;
        end
    end

    % Remove the same empty rows in every block so the multipliers
    % have identical row indices across regions.
    for i = 1:obj.Nregion
        AA{i}(Nrepeat,:) = [];
    end
    if nargin>2 && ~isempty(j)
        AA = AA{j};
    end
end
