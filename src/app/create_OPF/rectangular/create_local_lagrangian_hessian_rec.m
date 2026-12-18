function hess = create_local_lagrangian_hessian_rec(cost_param,lam,Ybus,Ccore,Nbus,Ngen,Nlimit)
    % create_local_lagrangian_hessian_rec - Form cost and bus curvature.
    %
    %   H = create_local_lagrangian_hessian_rec(cost_param, lam, ...
    %       Ybus, Ccore, Nbus, Ngen, Nlimit)
    %
    %   The columns of H follow [U; W; Pg; Qg]. cost_param is the vector
    %   of second derivatives with respect to active generation in p.u.
    %   lam follows the original local constraint rows. The final
    %   fixed-variable equalities are affine and contribute no curvature.
    %   Nlimit counts rated branches, each with two constrained ends.
    %   create_local_derivative_rec adds their curvature separately.
    %
    % See also preprocessing_hessian_rec, create_local_derivative_bl_rec.

    % Balance prices are signed. Also, a lower voltage bound enters
    % with a negative sign when both bounds use the same |V|^2 row.
    % Retain every weight, including negative and small positive ones.
    Ncore = size(Ccore,1);
    lam = lam(:);
    lam_v = lam(1:Nbus);
    % Skip both groups of branch limits. Scatter the core prices to
    % local bus rows. Copies have zero prices because only the owners
    % enforce nodal balance. A copy voltage can still enter the Hessian
    % through currents at neighboring core buses.
    Lam_v = diag_sparse(lam_v);
    Lam_p = diag_sparse(Ccore'*lam((1:Ncore)+Nbus+Nlimit*2));
    Lam_q = diag_sparse(Ccore'*lam((1:Ncore)+Nbus+Ncore+Nlimit*2));
    % Each squared voltage contributes 2*lam_v to its U and W diagonal.
    % Nodal injection curvature also contributes U/W cross terms.
    Vuu   = 2*Lam_v*speye(Nbus);
    Vww   = 2*Lam_v*speye(Nbus);
    [Suu,Suw] = preprocessing_hessian_rec(Ybus, Lam_p, Lam_q);
    % Generation enters the balance equations linearly. Only the
    % active power costs contribute to the generation blocks here.
    hess  = [Suu+Vuu,Suw, sparse(Nbus,Ngen*2);
             Suw',Suu+Vww, sparse(Nbus,Ngen*2);
             sparse(Ngen,Nbus*2),sparse(1:Ngen,1:Ngen,cost_param,Ngen,Ngen),sparse(Ngen,Ngen);
             sparse(Ngen,(Nbus+Ngen)*2)
            ];
end
