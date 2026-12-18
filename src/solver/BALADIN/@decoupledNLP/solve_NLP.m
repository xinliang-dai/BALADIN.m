function [x,s,lam_iq,lam_eq,sens,info]  = solve_NLP(nlp,z,s,lam_iq,lam_eq,lam,rho,mu)
    % solve_NLP - Solve one regional subproblem by sequential quadratic programming.
    %
    %   [x,s,lam_iq,lam_eq,sens,info] = ...
    %       nlp.solve_NLP(z,s,lam_iq,lam_eq,lam,rho,mu)
    %
    %   The caller supplies the current proximal center z, positive
    %   slacks s and local multipliers from the last coordinated step.
    %   lam is shared by all regions and has one entry per row of nlp.Ai.
    %   rho weights the proximal term and mu sets the target product of
    %   each slack and its multiplier.
    %
    %   x and the updated slacks and multipliers describe the evaluated
    %   regional point. The coordinator reads the local derivatives and
    %   KKT residuals from sens. info carries the unscaled cost, local
    %   bound violation and number of Newton steps for the iteration log.
    %
    % See also decoupledNLP.solve_nlp_sqp, run_distributed_algorithm.

    % Forward the entire primal-dual point, including the two local
    % multiplier blocks. sens is needed by the next coordination QP.
    [x,s,lam_iq,lam_eq,sens,info] = nlp.solve_nlp_sqp(z,s,lam_iq,lam_eq,lam,rho,mu);
end
