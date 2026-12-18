function jac_eq = create_local_jacobian_eq_rec(u,w,Ybus,Cg,Ccore,Nbus,Ngen,idx_bound)
    % create_local_jacobian_eq_rec - Differentiate local OPF equalities.
    %
    %   Jeq = create_local_jacobian_eq_rec(u,w,Ybus,Cg,Ccore, ...
    %       Nbus,Ngen,idx_bound)
    %
    %   Rows correspond to active and reactive power balance at core
    %   buses, followed by one equality for every fixed component of
    %   [U; W; Pg; Qg] listed in idx_bound. For Ncore = size(Ccore,1),
    %   Jeq has 2*Ncore + numel(idx_bound) rows and 2*(Nbus+Ngen)
    %   columns. Cg places each generator in its local bus row.
    %
    % See also create_local_jacobian_pf_rec, create_local_derivative_rec.

    % Restrict both P and Q rows to core buses. Keep every column,
    % including the neighboring voltages used to evaluate the currents.
    % Thus the P and Q generation blocks each reduce to -Ccore*Cg.
    Gbus = real(Ybus);
    Bbus = imag(Ybus);
    CCcore = blkdiag(Ccore,Ccore);
    if ~isempty(idx_bound)
        N    = numel(idx_bound);
        % Append one unit row for each fixed component, including W_ref.
        % Subtracting its specified value leaves this derivative unchanged.
        jac_eq = [CCcore*create_local_jacobian_pf_rec(u,w,Gbus,Bbus,Nbus,Ngen, Cg);
               sparse(1:N,idx_bound,ones(N,1),N,(Ngen+Nbus)*2)];
    else
        jac_eq = CCcore*create_local_jacobian_pf_rec(u,w,Gbus,Bbus,Nbus,Ngen, Cg);
    end
end
