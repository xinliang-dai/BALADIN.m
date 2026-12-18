function jac_volt = create_local_jacobian_volt_rec(u,w,Nbus,Ngen)
    % create_local_jacobian_volt_rec - Differentiate squared voltages.
    %
    %   Jv = create_local_jacobian_volt_rec(u, w, Nbus, Ngen)
    %
    %   The Nbus rows match the local voltages, core buses first.
    %   Columns follow the state order [U; W; Pg; Qg]. Both bounds
    %   vmin^2 <= u^2 + w^2 <= vmax^2 share a single Jacobian row.
    %   Keeping even unbounded rows preserves the multiplier indices.
    %
    % See also create_local_derivative_rec, create_local_jacobian_eq_rec.

    U        = diag_sparse(u);
    W        = diag_sparse(w);
    % d(U.^2 + W.^2) has nonzeros only at the two voltage components
    % belonging to the same bus. Generation columns are identically zero.
    jac_volt = [U*2,W*2,sparse(Nbus,Ngen*2)];
end
