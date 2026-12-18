function [Puu,Puw,Quu,Quw] = preprocessing_hessian_rec(Y, Lam_p, Lam_q, C)
    % preprocessing_hessian_rec - Weight the Hessians of P and Q by row.
    %
    %   [Suu, Suw] = preprocessing_hessian_rec(Ybus, Lam_p, Lam_q)
    %   [Puu, Puw, Quu, Quw] = preprocessing_hessian_rec(Y, Lam_p, Lam_q, C)
    %
    %   Lam_p and Lam_q are diagonal matrices of weights. Use the
    %   two-output form for nodal injections. For branch flows, Y is
    %   either Yf or Yt and C selects that end's voltage at each branch.
    %
    %   Each weighted power is quadratic in U and W. Its WW block equals
    %   its UU block, and its WU block is the transpose of its UW block.
    %   Two blocks therefore determine the whole voltage Hessian.
    %   The two-output form sums the P and Q contributions. Request
    %   all four outputs to obtain separate branch-flow blocks.
    %
    % See also create_local_derivative_rec.

    G  = real(Y);
    B  = imag(Y);

    % For a branch, multiplying by C' maps the weighted current rows
    % back to buses. Separate P and Q until the caller applies the
    % chain rule for squared apparent power at this end. For example,
    % the weighted active power contains U'*Lp_G*U + W'*Lp_G*W
    % and the mixed term U'*(Lp_B' - Lp_B)*W. This also holds when
    % transformer phase shifts make the admittance asymmetric.
    if nargout>2
        Lp_G  = C'* Lam_p * G;
        Lp_B  = C'* Lam_p * B;
        Lq_G  = C'* Lam_q * G;
        Lq_B  = C'* Lam_q * B;
        Puu   =  Lp_G + Lp_G';
        Quu   = -Lq_B - Lq_B';
        Puw   =  Lp_B'- Lp_B;
        Quw   =  Lq_G'- Lq_G;
    else
        % For bus injections C is the identity. Combine P and Q here
        % because the Lagrangian weights these constraints linearly.
        Lp_G  = Lam_p * G;
        Lp_B  = Lam_p * B;
        Lq_G  = Lam_q * G;
        Lq_B  = Lam_q * B;
        % Same-component terms symmetrize. Cross terms enter with
        % opposite signs from U .* imag(I) and W .* real(I).
        Puu   = Lp_G+Lp_G'-Lq_B-Lq_B';
        Puw   = Lp_B'-Lp_B+Lq_G'-Lq_G;
    end
end
