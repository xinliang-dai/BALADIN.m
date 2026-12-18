function [jac,Pu,Pw,Qu,Qw] = create_local_jacobian_pf_rec(u,w,G,B,N,Ngen, Cg, C)
    % create_local_jacobian_pf_rec - Differentiate bus and branch powers.
    %
    %   J = create_local_jacobian_pf_rec(u,w,G,B,N,Ngen,Cg)
    %   [J,Pu,Pw,Qu,Qw] = create_local_jacobian_pf_rec(u,w,G,B, ...
    %       N,Ngen,[],C)
    %
    %   G + j B is the admittance matrix for N bus currents or N branch
    %   currents at one end. Cg maps generators to buses. For branch
    %   currents C selects the voltage at the corresponding line end.
    %   J stacks active then reactive rows in [U; W; Pg; Qg] order.
    %   J has 2*N rows. Pu, Pw, Qu, Qw each have N rows and one
    %   column per local bus, including all neighboring copies.
    %
    % See also create_local_jacobian_eq_rec, create_local_derivative_bl_rec.

    % Current I = e + j f. For branch flows C selects the appropriate
    % endpoint voltage. For nodal balance the selection is the identity.
    e    = G*u - B*w;
    f    = G*w + B*u;
    if nargin<8
        % Every bus uses its own voltage in V .* conj(I).
        F    = diag_sparse(f);
        E    = diag_sparse(e);
        U    = diag_sparse(u);
        W    = diag_sparse(w);
    else
        % For either line end, S = (C*V) .* conj(I). Differentiating
        % the first factor gives C, while differentiating the current
        % leaves a diagonal of the selected terminal voltages.
        F    = diag_sparse(f)*C;
        E    = diag_sparse(e)*C;
        U    = diag_sparse(C*u);
        W    = diag_sparse(C*w);
    end
    UG   = U*G;
    UB   = U*B;
    WG   = W*G;
    WB   = W*B;
    % Apply the product rule to P = U.*e + W.*f and Q = W.*e - U.*f.
    % For example dP/du has a term E from the voltage and the two
    % terms U*G and W*B from the current's dependence on u.
    Pu   =   E + UG + WB;
    Qu   = - F + WG - UB;
    Pw   =   F + WG - UB;
    Qw   =   E - UG - WB;
    if nargin<8
        % Mismatch includes the injection terms -Cg*Pg and -Cg*Qg.
        jac = [Pu,Pw, - Cg, sparse(N,Ngen);
               Qu,Qw, sparse(N,Ngen), - Cg];
    else
        % Line powers depend only on voltages.
        jac = [Pu, Pw,  sparse(N,Ngen*2);
               Qu, Qw,  sparse(N,Ngen*2)];
    end
end
