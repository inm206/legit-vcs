#!/usr/bin/perl -w

# legit - a git-style version control system in Perl
# By Isaac Ngotho Mbira

use File::Copy;
use File::Compare;
use File::Copy::Recursive qw(dircopy);
use File::Copy::Recursive qw(rcopy);
use File::Path;

# Check that there are options provided as arguments
if (scalar @ARGV == 0) {
	print "Usage: legit.pl <command> [<args>]

These are the legit commands:
   init       Create an empty legit repository
   add        Add file contents to the index
   commit     Record changes to the repository
   log        Show commit log
   show       Show file at particular state
   rm         Remove files from the current directory and from the index
   status     Show the status of files in the current directory, index, and repository
   branch     list, create or delete a branch
   checkout   Switch branches or restore current directory files
   merge      Join two development histories together\n\n";
	exit 1;
}

if (-d ".legit" && $ARGV[0] ne "init") {
	open F, "<", ".legit/branch.txt";
	@get_branch = <F>;
	close F;
	$branch = $get_branch[0];

	open F, "<", ".legit/commit.txt";
	@get_commit = <F>;
	close F;
	$num = $get_commit[0];
} else {
	$num = 0;
	$branch = "master";
}

# Handle repo init
if ($ARGV[0] eq "init") {
	if (-d ".legit") {
		print "legit.pl: error: .legit already exists\n";
		exit 1;
	} else {
		mkdir ".legit";
		mkdir ".legit/branches";
		mkdir ".legit/branches/master";
		mkdir ".legit/branches/master/index";
		mkdir ".legit/branches/master/working";

		open F, ">", ".legit/branch.txt" or die "branch file write problem: $!";
		print F "master";
		close F;
		open F, ">", ".legit/commit.txt" or die "commit file write problem: $!";
		print F "0";
		close F;
		print "Initialized empty legit repository in .legit\n";
	}
}


# Handle adding of files to index
if ($ARGV[0] eq "add") {
	unless (-d ".legit") {
		print "legit.pl: error: no .legit directory containing legit repository exists\n";
		exit 1;
	}
	open F, "<", ".legit/branch.txt" or die;
	@get_branch = <F>;
	close F;
	$branch = $get_branch[0];
	shift @ARGV;
	foreach $file (@ARGV) {
		if (-e $file) {
			copy("$file", ".legit/branches/$branch/index/$file") or die;
		} 
		else {
			if (-e ".legit/branches/$branch/index/$file") {
				# print "legit.pl: error: can not open '$file'\n";
				# exit 1;
				unlink ".legit/branches/$branch/index/$file";
			} else {
				print "legit.pl: error: can not open '$file'\n";
			}
		}
	}
}


# Handle commit
if ($ARGV[0] eq "commit") {
	$escape = 0;
	if (scalar @ARGV == 2) {
		unless ($ARGV[1] eq "-m") {
			print "Commit must contain message. Usage ./legit.pl commit -m <COMMIT MESSAGE>\n";
			exit 1;
		}
	} else { # Handle optional -a flag
		if ($ARGV[1] eq "-a") {
			foreach $file (glob ".legit/branches/$branch/index/*") {
				@split = split('/', $file);
				$newFile = $split[4];
				copy("$newFile", "$file") or die;
				$escape = 1;
			}
		}
	}

	$flag = 0;
	$prev = $num - 1;

	# Empty index check to help with passing further test on checkout (subset2_22)
	$zero = 0;
	opendir(my $dh, ".legit/branches/$branch/index") or die "Not a directory";
	if (scalar(grep { $_ ne "." && $_ ne ".." } readdir($dh)) == 0) {
		$zero = 1;
	}

	if ($zero == 1 && $branch ne "master") {
		print "nothing to commit\n";
		exit 1;
	}
	
	# If -a option used
	if ($escape == 0) { 
		# Check for file changes in index before proceeding
		foreach $file (glob ".legit/branches/$branch/index/*") {
			@split = split('/', $file);
			$newFile = $split[4];
			if (compare("$file", ".legit/branches/$branch/$prev/$newFile") != 0) {
				$flag = 1;
			}
		}

		# Check if file in last commit no longer in directory
		foreach $file (glob ".legit/branches/$branch/$prev/*") {
			@split = split('/', $file);
			$newFile = $split[4];
			if (! -e ".legit/branches/$branch/index/$newFile") {
				$flag = 1;		
			}
		}
	}

	# If flag == 0, no file changes, nothing to commit
	if ($flag == 0 && $escape == 0) {
		print "nothing to commit\n";
		exit 1;
	}

	# Make folder for current commit
	mkdir ".legit/branches/$branch/$num";

	# Copy files from index to new commit folder
	foreach $file (glob ".legit/branches/$branch/index/*") {
		@split = split('/', $file);
		$newFile = $split[4];
		copy("$file", "${file}_") or die "Copy failed: $!";
		move("${file}_", ".legit/branches/$branch/$num/$newFile") or die "Commit failed: $!";
	}

	#Set state of working directory at this commit
	foreach $file (glob "*") {
		if (! -d $file) {
			copy("$file", ".legit/branches/$branch/working/$file") or die "Copy failed: $!";
		}
	}

	# Write to log file
	if (-e ".legit/log.txt") {
		open F, "<", ".legit/log.txt" or die "log file read problem: $!";
		@log = <F>;
		close F;
		open F, ">", ".legit/log.txt" or die "log file write problem: $!";
		if ($escape == 0) {
			print F "$num $ARGV[2]\n";
		} else {
			print F "$num $ARGV[3]\n";
		}
		print F @log;
	} else {
		open F, ">", ".legit/log.txt" or die "log file write problem: $!";
		if ($escape == 0) {
			print F "$num $ARGV[2]\n";
		} else {
			print F "$num $ARGV[3]\n";
		}
	}

	# Success message
	print "Committed as commit $num\n";

	# Increment commit number tracker
	$num++;
	open F, ">", ".legit/commit.txt" or die "commit file write problem: $!";
	print F "$num";
	close F;
}


# Handle log
if ($ARGV[0] eq "log") {
	open F, "<", ".legit/log.txt" or die "Could not open log file: $!";
	@log = <F>;
	print @log;
}


# Handle show
if ($ARGV[0] eq "show") {

	@split = split(':', $ARGV[1]);

	if ($split[0] eq "") {

		$split[0] = "index";
		if (-e ".legit/branches/$branch/$split[0]/$split[1]") {
			open F, "<", ".legit/branches/$branch/$split[0]/$split[1]" or die;
			@file = <F>;
			print @file;
		} else {
			print "legit.pl: error: '$split[1]' not found in index\n";
			exit 1;
		}
	} else {
		if (-d ".legit/branches/$branch/$split[0]") {
			if (-e ".legit/branches/$branch/$split[0]/$split[1]") {
				open F, "<", ".legit/branches/$branch/$split[0]/$split[1]" or die;
				@file = <F>;
				print @file;
			} else {
				 print "legit.pl: error: '$split[1]' not found in commit $split[0]\n";
				 exit 1;
			}
		} else {
			print "legit.pl: error: unknown commit '$split[0]'\n";
			exit 1;
		}
	}
}


# Handle rm
if ($ARGV[0] eq "rm") {
	# Check for options
	$cached = 0;
	$force = 0;
	if (scalar @ARGV >= 3) {
		if ($ARGV[1] eq "--force" || $ARGV[2] eq "--force") {
			$force = 1;
		}
		if ($ARGV[1] eq "--cached" || $ARGV[2] eq "--cached") {
			$cached = 1;
		}
	}

	$num -= 1;
	$prev = $num - 1;

	while ($ARGV[0] eq "rm" || $ARGV[0] eq "--force" || $ARGV[0] eq "--cached") {
		shift @ARGV;
	}

	foreach $file (@ARGV) {

		$stop = 0;

		#Error states
		if (! -e ".legit/branches/$branch/index/$file") {
			print "legit.pl: error: '$file' is not in the legit repository\n";
			exit 1;
		}
		
		if (-e ".legit/branches/$branch/$num/$file" && $cached == 0 && $force == 0) {
			if (compare(".legit/branches/$branch/$num/$file", "$file") != 0 && compare(".legit/branches/$branch/index/$file", ".legit/branches/$branch/$num/$file") != 0 && compare(".legit/branches/$branch/index/$file", "$file") != 0) {
				print "legit.pl: error: '$file' in index is different to both working file and repository\n";
				$stop = 1;
			}
			if (compare(".legit/branches/$branch/$num/$file", "$file") != 0 && compare(".legit/branches/$branch/index/$file", ".legit/branches/$branch/$num/$file") != 0 && compare(".legit/branches/$branch/index/$file", "$file") == 0) {
				print "legit.pl: error: '$file' has changes staged in the index\n";
				$stop = 1;
			}
			if (compare(".legit/branches/$branch/$num/$file", "$file") != 0 && compare(".legit/branches/$branch/index/$file", ".legit/branches/$branch/$num/$file") == 0 && compare(".legit/branches/$branch/index/$file", "$file") != 0) {
				print "legit.pl: error: '$file' in repository is different to working file\n";
				$stop = 1;
			}
			if (compare(".legit/branches/$branch/index/$file", ".legit/branches/$branch/$num/$file") != 0 && $stop != 1) {
				print "File in index directory changed since last commit\n";
				$stop = 1;
			}
		} 

		if (-e ".legit/branches/$branch/$num/$file" && $cached == 1 && $force == 0) {
			if (compare(".legit/branches/$branch/index/$file", ".legit/branches/$branch/$num/$file") != 0 && compare(".legit/branches/$branch/index/$file", "$file") != 0 && compare("$file", ".legit/branches/$branch/index/$file") == 0) {
				$stop = 1;
				print "legit.pl: error: '$file' has changes staged in the index\n";
			}
			if (compare("$file", ".legit/branches/$branch/index/$file") != 0 && compare(".legit/branches/$branch/index/$file", ".legit/branches/$branch/$num/$file") != 0 && compare("$file", ".legit/branches/$branch/index/$file") != 0) {
				$stop = 1;
				print "legit.pl: error: '$file' in index is different to both working file and repository\n";
			}
		}

		if (! -e ".legit/branches/$branch/$prev/$file" && ! -e ".legit/branches/$branch/$num/$file" && -e ".legit/branches/$branch/index/$file" && compare(".legit/branches/$branch/index/$file", "$file") == 0 && $stop != 1 && $cached == 0) {
			print "legit.pl: error: '$file' has changes staged in the index\n";
			$stop = 1;
		}


		if (-e ".legit/branches/$branch/$prev/$file" && ! -e ".legit/branches/$branch/$num/$file" && -e ".legit/branches/$branch/index/$file" && $stop != 1 && $cached == 0){
			print "legit.pl: error: '$file' has changes staged in the index\n";
			$stop = 1;
		}

		# File removal
		if ($stop == 0 && $cached == 0 && $force == 0) {
			if ($branch eq "master") {
				unlink "$file", ".legit/branches/$branch/index/$file";
			} else {
				unlink ".legit/branches/$branch/working/$file", ".legit/branches/$branch/index/$file";
			}
		}
		if ($stop == 0 && $cached == 1 && $force == 0) {
			unlink ".legit/branches/$branch/index/$file";
		}
		if (($stop == 1 || $stop == 0) && $cached == 0 && $force == 1) {
			if ($branch eq "master") {
				unlink "$file", ".legit/branches/$branch/index/$file";
			} else {
				unlink ".legit/branches/$branch/working/$file", ".legit/branches/$branch/index/$file";
			}
		}
		if (($stop == 1 || $stop == 0) && $cached == 1 && $force == 1) {
			unlink ".legit/branches/$branch/index/$file";
		}
	}
}


# Handle status
if ($ARGV[0] eq "status") {
	my @results;
	## Get latest commit number for current branch
	$num = 0;
	$dir_name = ".legit/branches/$branch/$num";
	while (-d $dir_name) {
		$num += 1;
		$dir_name = ".legit/branches/$branch/$num";
	}
	$num -= 1;

	# Generate various status messages, add to array to print in sorted order
	foreach $file (glob "*") {

		if (-e ".legit/branches/$branch/$num/$file") {
			if (compare(".legit/branches/$branch/$num/$file", "$file") != 0 && -e ".legit/branches/$branch/index/$file" && compare(".legit/branches/$branch/index/$file", ".legit/branches/$branch/$num/$file") != 0 && compare(".legit/branches/$branch/index/$file", "$file") != 0) {
				
				push @results, "$file - file changed, different changes staged for commit\n";
			}
			if (compare(".legit/branches/$branch/$num/$file", "$file") != 0 && compare(".legit/branches/$branch/index/$file", ".legit/branches/$branch/$num/$file") != 0 && compare(".legit/branches/$branch/index/$file", "$file") == 0) {
				push @results, "$file - file changed, changes staged for commit\n";
			}
			if (compare(".legit/branches/$branch/$num/$file", "$file") != 0 && compare(".legit/branches/$branch/index/$file", ".legit/branches/$branch/$num/$file") == 0 && compare(".legit/branches/$branch/index/$file", "$file") != 0) {
				push @results, "$file - file changed, changes not staged for commit\n";
			}
			if (compare(".legit/branches/$branch/$num/$file", "$file") == 0 && compare(".legit/branches/$branch/index/$file", ".legit/branches/$branch/$num/$file") == 0 && compare(".legit/branches/$branch/index/$file", "$file") == 0) {
				push @results, "$file - same as repo\n";
			}
			if (compare(".legit/branches/$branch/$num/$file", "$file") != 0 && ! -e ".legit/branches/$branch/index/$file") {
	
				push @results, "$file - untracked\n";
			}
		} else {
			if (-e ".legit/branches/$branch/index/$file") {
				if (compare(".legit/branches/$branch/index/$file", "$file") == 0) {
					push @results, "$file - added to index\n";
				}
			} else {
				push @results, "$file - untracked\n";
			}
		}
	}

	foreach $file (glob ".legit/branches/$branch/$num/*") {
		@split = split('/', $file);
		$newFile = $split[4];
		if (! -e "$newFile") {
			if (-e ".legit/branches/$branch/index/$newFile") {
				push @results, "$newFile - file deleted\n";
			} else {
				push @results, "$newFile - deleted\n";
			}

		}
	}
	@results = sort @results;
	print @results;
}

# Handle branch
if ($ARGV[0] eq "branch") {
	if (scalar @ARGV == 1) {
		if (! -d ".legit/branches/$branch/0") {
			print "legit.pl: error: your repository does not have any commits yet\n";
			exit 1;
		}
		# print branch names from folders in branches directory
		foreach $file (glob ".legit/branches/*") { 
			if (-d $file) {
				@split = split('/', $file);
				$newFile = $split[2];
				if ($newFile ne "index") {
					print "$newFile\n"; 
				}
			}
		}

		exit 0;
	}
	# Branch delete
	if ($ARGV[1] eq "-d") {
		if ($ARGV[2] eq "master") {
			print "legit.pl: error: can not delete branch 'master'\n";
			exit 1;
		}
		if (-d ".legit/branches/$ARGV[2]") {
			rmtree ".legit/branches/$ARGV[2]";
			print "Deleted branch '$ARGV[2]'\n";
			exit 0;
		} else {
			print "legit.pl: error: branch '$ARGV[2]' does not exist\n";
			exit 1;
		}
	} else { # Create branch
		if ($ARGV[1] eq "master") {
			print "legit.pl: error: branch 'master' already exists\n";
			exit 1;
		} else {

			if (! -d ".legit/branches/$ARGV[1]") {
				mkdir ".legit/branches/$ARGV[1]";
				foreach $file (glob ".legit/branches/$branch/*") {
					@split = split('/', $file);
					$newFile = $split[3];
					dircopy("$file", ".legit/branches/$ARGV[1]/$newFile");
				}
			} else {
				print "legit.pl: error: branch '$ARGV[1]' already exists\n";
				exit 1;
			}
		}
	}
}


# Handle checkout
if ($ARGV[0] eq "checkout") {
	if (-d ".legit/branches/$ARGV[1]") {
		open F, ">", ".legit/branch.txt" or die "branch file write problem: $!";
		print F "$ARGV[1]";
		close F;

		foreach $file (glob "*") {
			if (! -d $file) {

				if (compare("$file", ".legit/branches/$branch/working/$file") == 0) {
					unlink $file;
				}
			}
		}

		# if ($ARGV[1] ne "master") {
		# 	foreach $file (glob ".legit/branches/$branch/working/*") {
		# 		@split = split('/', $file);
		# 		$newFile = $split[4];
		# 		if (! -e ".legit/branches/$ARGV[1]/working/$newFile") {
		# 			rcopy("$file", "$newFile") or die "Copy failed: $!";
		# 		}
		# 	}
		# }

		foreach $file (glob ".legit/branches/$ARGV[1]/working/*") {
			@split = split('/', $file);
			$newFile = $split[4];
			if (! -e $newFile) {
				rcopy("$file", "$newFile") or die "Copy failed: $!";
			}
		}

		foreach $file (glob ".legit/branches/$branch/index/*") {
			@split = split('/', $file);
			$newFile = $split[4];
			rcopy("$file", ".legit/branches/$ARGV[1]/index/$newFile") or die "Copy failed: $!";
		}

		print "Switched to branch '$ARGV[1]'\n";
		exit 0;
	} else {
		print "legit.pl: error: unknown branch '$ARGV[1]'\n";
		exit 1;
	}
}

# Handle merge
if ($ARGV[0] eq "merge") {
	# Magical merge code for HD
}