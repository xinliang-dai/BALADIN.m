function [Jac_bl, Hess_bl] = create_local_derivative_bl_rec(u,w,lam_f,lam_t,Yf,Yt,Nbus,Ngen,Nbranch,idx_limit,Cf,Ct,ineq_line)
    % create_local_derivative_bl_rec - Differentiate branch MVA limits.
    %
    %   [J,H] = create_local_derivative_bl_rec(u,w,lam_f,lam_t,Yf,Yt, ...
    %       Nbus,Ngen,Nbranch,idx_limit,Cf,Ct,ineq_line)
    %
    %   Yf and Yt map u + j w to the Nbranch currents at each end.
    %   Cf and Ct select the corresponding terminal voltages. The
    %   callback ineq_line supplies the powers in the same row order.
    %
    %   J stacks the from-end then the to-end rows for idx_limit.
    %   Its 2*numel(idx_limit) rows use columns [U; W; Pg; Qg].
    %   H is the weighted sum of their Hessians. lam_f and lam_t are
    %   diagonal matrices, with zeros on the unrated branch rows.
    %   Request just J to skip curvature and pass [] for both weights.
    %
    % See also create_local_branch_limit_rec, create_local_jacobian_pf_rec.

    % Use the same branch powers as the constraint evaluation. This
    % avoids confusing net bus injection with a single line-end flow.
    Gf     = real(Yf);
    Bf     = imag(Yf);
    Gt     = real(Yt);
    Bt     = imag(Yt);
    % The optional second output includes every row of Yf and Yt.
    [~,Sft]   = ineq_line([u;w]);
    % from side
    Pf        = Sft(1:Nbranch);
    Qf        = Sft((1:Nbranch)+Nbranch);
    % to side
    Pt        = Sft((1:Nbranch)+Nbranch*2);
    Qt        = Sft((1:Nbranch)+Nbranch*3);
    PQf       = [diag_sparse(Pf(idx_limit)), diag_sparse(Qf(idx_limit))];
    PQt       = [diag_sparse(Pt(idx_limit)), diag_sparse(Qt(idx_limit))];
    PQft      = 2*blkdiag(PQf,PQt);
    % d(P^2 + Q^2) = 2 P dP + 2 Q dQ. Restrict the flow Jacobian
    % to rated rows before applying this product at each branch end.
    [PQf_x,Pfu,Pfw,Qfu,Qfw]  = create_local_jacobian_pf_rec(u,w,Gf,Bf,Nbranch,Ngen, [],Cf);
    [PQt_x,Ptu,Ptw,Qtu,Qtw]  = create_local_jacobian_pf_rec(u,w,Gt,Bt,Nbranch,Ngen, [],Ct);
    idx_both  = vertcat(idx_limit,idx_limit+Nbranch);
    PQft_x = vertcat(PQf_x(idx_both,:),PQt_x(idx_both,:));
    Jac_bl = PQft*PQft_x;
    if nargout>1
        % For one end, the Hessian of P^2 + Q^2 has two contributions.
        %   2*(P*H_P + Q*H_Q)          from the curvature of P and Q
        %   2*(J_P'*J_P + J_Q'*J_Q)    from their row gradients
        % lam_f or lam_t weights each branch before summing. The first
        % contribution has skew-symmetric UW blocks. The second requires
        % separate UW and WU products to keep the full Hessian symmetric.
        lamf_Pf = diag_sparse(Pf)*lam_f;
        lamf_Qf = diag_sparse(Qf)*lam_f;
        [Pfuu,Pfuw,Qfuu,Qfuw] = preprocessing_hessian_rec(Yf, lamf_Pf, lamf_Qf, Cf);
        Hfuu = 2*( Pfuu+Qfuu + Pfu'*lam_f*Pfu+Qfu'*lam_f*Qfu);
        Hfuw = 2*( Pfuw+Qfuw + Pfu'*lam_f*Pfw+Qfu'*lam_f*Qfw);
        Hfwu = 2*(-Pfuw-Qfuw + Pfw'*lam_f*Pfu+Qfw'*lam_f*Qfu);
        Hfww = 2*( Pfuu+Qfuu + Pfw'*lam_f*Pfw+Qfw'*lam_f*Qfw);
        % The receiving end has its own admittance and multiplier.
        lamt_Pt = diag_sparse(Pt)*lam_t;
        lamt_Qt = diag_sparse(Qt)*lam_t;
        [Ptuu,Ptuw,Qtuu,Qtuw] = preprocessing_hessian_rec(Yt, lamt_Pt, lamt_Qt, Ct);
        Htuu = 2*( Ptuu+Qtuu + Ptu'*lam_t*Ptu+Qtu'*lam_t*Qtu);
        Htuw = 2*( Ptuw+Qtuw + Ptu'*lam_t*Ptw+Qtu'*lam_t*Qtw);
        Htwu = 2*(-Ptuw-Qtuw + Ptw'*lam_t*Ptu+Qtw'*lam_t*Qtu);
        Htww = 2*( Ptuu+Qtuu + Ptw'*lam_t*Ptw+Qtw'*lam_t*Qtw);
        Hess_bl = [Hfuu+Htuu, Hfuw+Htuw, sparse(Nbus,Ngen*2);
                   Hfwu+Htwu, Hfww+Htww, sparse(Nbus,Ngen*2);
                   sparse(Ngen*2,(Nbus+Ngen)*2)];
    end
end
