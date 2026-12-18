classdef AlgOption
    % AlgOption - Configure local NLP solves and BALADIN coordination.
    %
    %   option = AlgOption.serial(opt)
    %
    %   Run baladin_options to obtain opt. The serial configuration
    %   selects analytical derivatives, regional SQP and a condensed
    %   coordination system solved by MATLAB backslash.
    %
    %     opt = baladin_options('max_iter',80,'print_level',5);
    %     option = AlgOption.serial(opt);
    %     option.iter_max       % 80 BALADIN iterations at most
    %     option.print_level    % 1 prints the BALADIN iteration table
    %
    % See also baladin_options, initialALADIN, run_distributed_algorithm.
    properties
        % At x0, gmax caps the scaled regional cost gradient 1-norm
        % and the largest absolute entry of each nonlinear Jacobian row.
        gmax          double    = 1
        iter_max      double    = 200    % Maximum BALADIN iterations
        tol           double    = 1e-6   % Scaled KKT and barrier tolerance
        mu0           double    = 0.1    % Initial complementarity target
        rho0          double    = 1      % Local proximal penalty
        print_level   int16     = 0      % 1 prints the BALADIN iteration table
    end

    methods (Static)
        function obj = serial(opt)
            % serial - Map public options to regional and coordination settings.
            %
            %   option = AlgOption.serial(opt)
            %
            %   opt.max_iter maps to iter_max and opt.rho to rho0. tol,
            %   mu0 and gmax keep their public names. run_distopf handles
            %   start and boundary_weight during model assembly and checks
            %   feasibility_tol on the reconstructed network.
            %
            % See also baladin_options, decoupledNLP.solve_nlp_sqp,
            %          localDerivative.condensing_derivatives.

            obj = AlgOption;
            % Only public level 5 prints the outer table. Public levels
            % 0 and 1 keep the iteration loop quiet. run_distopf prints
            % the solution summary at levels 1 and 5.
            obj.print_level = double(opt.print_level == 5);
            obj.iter_max = opt.max_iter;
            obj.tol = opt.tol;
            obj.rho0 = opt.rho;
            obj.mu0 = opt.mu0;
            obj.gmax = opt.gmax;
        end
    end
end
