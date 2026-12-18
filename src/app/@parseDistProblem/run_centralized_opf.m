function [xref, fref] = run_centralized_opf(obj, solver, coordinate)
    % run_centralized_opf - Express a reference AC OPF in regional order.
    %
    %   [xref, fref] = problem.run_centralized_opf('matpower','rectangular')
    %
    %   For each region, xref stacks [U; W; Pg; Qg] in per unit.
    %   The MATPOWER reference cost fref includes constant cost terms.
    %   xref follows the same order as vertcat(x0{:}) from the matching
    %   create_distributed_opf call. In the nine-bus example it contains
    %   18 entries for region 1 followed by 14 entries for region 2.
    %
    % See also MatPowerCasefile.run_opf_matpower, create_distributed_opf.

    if nargin > 1, validatestring(solver,{'matpower'}); end
    if nargin > 2, validatestring(coordinate,{'rectangular'}); end

    % Solve the unsplit network once. Its parent row numbers are the
    % ones stored by split_mpc before local buses were renumbered.
    obj = obj.run_opf_matpower();
    result = obj.result;
    if ~result.success
        error('baladin:reference', 'The centralized MATPOWER OPF did not converge.');
    end

    % MATPOWER cost curves take dispatch in MW. Use the solved gen
    % table here and the per-unit extractResult values below. A second
    % group of cost rows, when present, prices reactive generation.
    [~,PG,QG] = idx_gen;
    dispatch = obj.gen(:,PG);
    if size(obj.gencost,1) == 2*size(obj.gen,1)
        dispatch = [dispatch;obj.gen(:,QG)];
    end
    fref = sum(totcost(obj.gencost,dispatch));

    % Core bus voltages precede copies. Reuse the owner's solved voltage
    % at every copy so the reference satisfies all consensus equations.
    % Each generator belongs only to its core region, including when
    % multiple generators share a bus or a region owns no generators.
    xref = cell(obj.Nregion,1);
    for i = 1:obj.Nregion
        id_bus = vertcat(obj.global_info.id_core_bus{i},obj.global_info.id_copy_bus{i});
        id_gen = obj.global_info.id_gen{i};
        Va_ref = result.Va(id_bus,1);
        Vm_ref = result.Vm(id_bus,1);
        Pg_ref = result.Pg(id_gen,1);
        Qg_ref = result.Qg(id_gen,1);
        % MATPOWER reports polar voltages. Convert after indexing so
        % U and W match the order used by create_local_opf_rec.
        U_ref = Vm_ref.*cos(Va_ref);
        W_ref = Vm_ref.*sin(Va_ref);
        xref{i} = vertcat(U_ref, W_ref, Pg_ref, Qg_ref);
    end
    xref = vertcat(xref{:});
end
