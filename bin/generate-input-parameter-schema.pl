#!/usr/bin/env perl
use ICANN::RST;
use feature qw(say);
use constant SAFE_FILENAME_REGEXP => '^[A-Za-z0-9-_\.]+$';
use strict;

$YAML::XS::Boolean = q{JSON::PP};

say STDERR 'mirroring test specs...';
my $spec = (exists($ENV{RST_TEST_SPEC_VERSION}) ? ICANN::RST::Spec->new_from_version($ENV{RST_TEST_SPEC_VERSION}) : ICANN::RST::Spec->new($ENV{RST_TEST_SPEC_FILE}));

say STDERR 'extracting input parameter schemas...';
my $schema = {};
foreach my $input ($spec->inputs) {

    if (!exists($input->{Schema})) {
        printf(STDERR "missing schema for '%s'\n", $input->id);
        exit(1);

    } else {
        $schema->{$input->id} = $input->{Schema};

    }

    $schema->{$input->id}->{'description'} = $input->{Description};
    $schema->{$input->id}->{'example'} = $input->example if (exists($input->{'Example'}));

    if (!exists($schema->{$input->id}->{pattern}) && q{file} eq $input->type) {
        $schema->{$input->id}->{pattern} = SAFE_FILENAME_REGEXP;
    }

    munge_schema($schema->{$input->id}, $input->{id});
}

say STDERR 'generating YAML fragment for input parameter schemas...';
$YAML::XS::SortKeys = 1;

my $yaml = YAML::XS::Dump($schema);
$yaml =~ s/^-+\n//g;

print $yaml;

say STDERR 'done';

sub munge_schema {
    my ($schema, $id) = @_;

    if (!exists($schema->{example}) && exists($schema->{default})) {
        $schema->{example} = $schema->{default};
    }

    if ('string' eq $schema->{type}) {
        if ('url' eq $schema->{format}) {
            if ($id =~/baseURLs?$/i) {
                $schema->{'x-field-extra-annotation'} = '@org.icann.rst.commons.annotations.ValidRdapBaseUrl';

            } else {
                $schema->{'x-field-extra-annotation'} = '@org.icann.rst.commons.annotations.ValidUrl';

            }

        } elsif ('hostname' eq $schema->{format}) {
            $schema->{'x-field-extra-annotation'} = '@org.icann.rst.commons.annotations.ValidHostname';

        }

    } elsif ('object' eq $schema->{type}) {
        foreach my $property (keys(%{$schema->{properties}})) {
            munge_schema($schema->{properties}->{$property}, $id);
        }

    } elsif ('array' eq $schema->{type}) {
        if ('ipv4' eq $schema->{items}->{format}) {
            $schema->{'x-field-extra-annotation'} = '@org.icann.rst.commons.annotations.ValidIpv4List';

        } elsif ('ipv6' eq $schema->{items}->{format}) {
            $schema->{'x-field-extra-annotation'} = '@org.icann.rst.commons.annotations.ValidIpv6List';

        } elsif ('hostname' eq $schema->{items}->{format}) {
            $schema->{'x-field-extra-annotation'} = '@org.icann.rst.commons.annotations.ValidHostnameList';

        } else {
            munge_schema($schema->{items}, $id) if ($schema->{items});

        }
    }
}
