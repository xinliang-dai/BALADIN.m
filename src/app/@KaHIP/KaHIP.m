classdef KaHIP
    % KaHIP - Partition a MATPOWER network with the serial KaFFPa program.
    %
    %   From the project root, run
    %     setup_baladin
    %     [region,ties,row] = KaHIP.partition('case118',5);
    %     [results, flag] = run_distopf('case118',region,struct('start','case'));
    %
    %   Only partition generation needs KaFFPa. Reading a saved CSV and
    %   inspecting the weighted network both work without the executable.
    %
    % See also MatPowerCasefile.read_partition, test_kahip, run_distopf.

    methods (Static)
        [A,rows,nb] = network(casedata)
        [region,ties,row] = partition(casedata,k,seed)
    end
end
